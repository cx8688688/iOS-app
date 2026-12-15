import assert from 'node:assert/strict'
import { generateKeyPairSync, verify } from 'node:crypto'
import test from 'node:test'
import { readStatus } from './app_store_status.mjs'

const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'prime256v1' })
const env = {
  VIGOR_BUILD: '10', ASC_KEY_ID: 'EXAMPLE123', ASC_ISSUER_ID: '12345678-abcd-4123-aaaa-123456789012',
  ASC_PRIVATE_KEY_BASE64: Buffer.from(privateKey.export({ type: 'pkcs8', format: 'pem' })).toString('base64')
}
const app = { data: [{ id: '123', attributes: { bundleId: 'com.chenghao.trainlog' } }] }
const upload = { attributes: { cfBundleVersion: '10', state: { state: 'COMPLETE' } }, relationships: { build: { data: { id: 'b' } } } }
const build = { type: 'builds', id: 'b', attributes: { version: '10', processingState: 'VALID', buildAudienceType: 'INTERNAL_ONLY', expired: false } }

test('only two scoped GETs, exact Vigor app and requested internal build', async () => {
  const replies = [app, { data: [upload], included: [build] }]
  const result = await readStatus(env, async (url, options) => {
    const path = url.slice('https://api.appstoreconnect.apple.com'.length)
    assert.equal(new URL(url).origin, 'https://api.appstoreconnect.apple.com')
    assert.equal(options.method, 'GET')
    assert.equal(options.redirect, 'error')
    assert.ok(path.startsWith(replies.length === 2 ? '/v1/apps?filter[bundleId]=com.chenghao.trainlog&' : '/v1/apps/123/buildUploads?filter[cfBundleVersion]=10&'))
    const [header, claim, sig] = options.headers.Authorization.slice(7).split('.')
    assert.deepEqual(JSON.parse(Buffer.from(claim, 'base64url')).scope, ['GET ' + path])
    assert.ok(verify('sha256', Buffer.from(header + '.' + claim), { key: publicKey, dsaEncoding: 'ieee-p1363' }, Buffer.from(sig, 'base64url')))
    return Response.json(replies.shift())
  })
  assert.equal(replies.length, 0)
  assert.equal(result, 'VALID_INTERNAL_ONLY')
})

test('invalid inputs never reach Apple', async () => {
  for (const change of [{ VIGOR_BUILD: '1&x' }, { ASC_KEY_ID: 'bad' }, { ASC_ISSUER_ID: 'bad' }, { ASC_PRIVATE_KEY_BASE64: 'bad' }]) {
    await assert.rejects(readStatus({ ...env, ...change }, () => assert.fail()), /Invalid/)
  }
})

test('missing, pending, failed or unexpected audience cannot become internal success', async () => {
  for (const [reply, expected] of [
    [{ data: [] }, 'NOT_FOUND'],
    [{ data: [{ attributes: { ...upload.attributes, state: { state: 'PROCESSING' } } }] }, 'PROCESSING'],
    [{ data: [{ attributes: { ...upload.attributes, state: { state: 'FAILED' } } }] }, 'FAILED'],
    [{ data: [upload], included: [{ ...build, attributes: { ...build.attributes, buildAudienceType: 'APP_STORE_ELIGIBLE' } }] }, 'CHECK_AUDIENCE']
  ]) {
    const replies = [app, reply]
    assert.equal(await readStatus(env, async () => Response.json(replies.shift())), expected)
  }
})
