#!/usr/bin/env node
// Fetch the active App Store Connect profile for the TrustMe bundle ID via
// the App Store Connect API, creating it when none exists. This avoids the
// manual Certificates, Identifiers & Profiles web flow: with an ASC API key
// and an existing Apple Distribution certificate, CI can provision itself.
//
// Usage: node ci/fetch-or-create-profile.mjs <key.p8> <bundle-id> <output>
// Env: ASC_KEY_ID, ASC_ISSUER_ID
import { createSign } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';

const [keyPath, bundleId, outputPath] = process.argv.slice(2);
const keyId = process.env.ASC_KEY_ID;
const issuerId = process.env.ASC_ISSUER_ID;
if (!keyPath || !bundleId || !outputPath || !keyId || !issuerId) {
  console.error('Usage: fetch-or-create-profile.mjs <key.p8> <bundle-id> <output> (env ASC_KEY_ID, ASC_ISSUER_ID)');
  process.exit(1);
}

function base64url(input) {
  return Buffer.from(input).toString('base64url');
}

function makeToken() {
  const header = base64url(JSON.stringify({ alg: 'ES256', kid: keyId, typ: 'JWT' }));
  const now = Math.floor(Date.now() / 1000);
  const payload = base64url(JSON.stringify({
    iss: issuerId,
    iat: now,
    exp: now + 15 * 60,
    aud: 'appstoreconnect-v1',
  }));
  const signer = createSign('SHA256');
  signer.update(`${header}.${payload}`);
  const signature = signer.sign({ key: readFileSync(keyPath, 'utf8'), dsaEncoding: 'ieee-p1363' });
  return `${header}.${payload}.${signature.toString('base64url')}`;
}

const token = makeToken();

async function api(path, options = {}) {
  const response = await fetch(`https://api.appstoreconnect.apple.com${path}`, {
    ...options,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
      ...(options.headers || {}),
    },
  });
  const text = await response.text();
  let body = null;
  try { body = text ? JSON.parse(text) : null; } catch { /* keep null */ }
  if (!response.ok) {
    const detail = body?.errors?.map((e) => `${e.title}: ${e.detail}`).join('; ') || text;
    throw new Error(`App Store Connect API ${options.method || 'GET'} ${path} failed (${response.status}): ${detail}`);
  }
  return body;
}

const bundleIds = await api(`/v1/bundleIds?filter[identifier]=${encodeURIComponent(bundleId)}&limit=10`);
const bundle = bundleIds.data.find((entry) => entry.attributes.identifier === bundleId);
if (!bundle) {
  console.error(`::error::No App ID registered for ${bundleId}. Register it once in Certificates, Identifiers & Profiles > Identifiers.`);
  process.exit(1);
}

// Ensure Sign in with Apple capability on the App ID
try {
  const caps = await api(`/v1/bundleIds/${bundle.id}/bundleIdCapabilities?limit=100`);
  if (!caps.data.some(c=>c.attributes.capabilityType==='APPLE_ID_AUTH')) {
    await api('/v1/bundleIdCapabilities',{method:'POST',body:JSON.stringify({data:{type:'bundleIdCapabilities',attributes:{capabilityType:'APPLE_ID_AUTH',settings:[{key:'APPLE_ID_AUTH_APP_CONSENT',options:[{key:'PRIMARY_APP_CONSENT'}]}]},relationships:{bundleId:{data:{type:'bundleIds',id:bundle.id}}}}})});
    console.log('Enabled Sign in with Apple capability.');
  }
} catch(e){ console.log('Capability check: '+e.message); }

const certificates = await api('/v1/certificates?filter[certificateType]=DISTRIBUTION&limit=50');
const now = new Date();
const certificate = certificates.data
  .filter((entry) => new Date(entry.attributes.expirationDate) > now)
  .sort((a, b) => new Date(b.attributes.expirationDate) - new Date(a.attributes.expirationDate))[0];
if (!certificate) {
  console.error('::error::No active Apple Distribution certificate in this team. Create one (Certificates > + > Apple Distribution) and export its .p12.');
  process.exit(1);
}

const profiles = await api(
  '/v1/profiles?filter[profileType]=IOS_APP_STORE&filter[profileState]=ACTIVE&include=bundleId,certificates&limit=100',
);
const existing = profiles.data.find((profile) => {
  const rel = profile.relationships || {};
  return rel.bundleId?.data?.id === bundle.id &&
    (rel.certificates?.data || []).some((entry) => entry.id === certificate.id);
});

let profile = existing;
if (profile) {
  const content = Buffer.from(profile.attributes.profileContent,'base64').toString('latin1');
  if (!content.includes('applesignin')) {
    console.log('Existing profile lacks Sign in with Apple, recreating.');
    await api(`/v1/profiles/${profile.id}`,{method:'DELETE'});
    profile = null;
  } else {
    console.log(`Using existing App Store profile ${profile.attributes.name} (${profile.id}).`);
  }
}
if (!profile) {
  const created = await api('/v1/profiles', {
    method: 'POST',
    body: JSON.stringify({
      data: {
        type: 'profiles',
        attributes: { name: 'TrustMe App Store CI ' + Date.now(), profileType: 'IOS_APP_STORE' },
        relationships: {
          bundleId: { data: { type: 'bundleIds', id: bundle.id } },
          certificates: { data: [{ type: 'certificates', id: certificate.id }] },
        },
      },
    }),
  });
  profile = created.data;
  console.log(`Created App Store profile ${profile.attributes.name} (${profile.id}).`);
}

writeFileSync(outputPath, Buffer.from(profile.attributes.profileContent, 'base64'));
