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
    const path = decodeURIComponent(url.slice('https://api.appstoreconnect.apple.com'.length))
    assert.match(url, /filter%5B\w+%5D=/)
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

test('a 500 can be isolated without broadening either app or upload filter', async t => {
  const warn = t.mock.method(console, 'warn', () => {})
  const replies = [500, app, 500, { data: [] }]
  const lookups = []
  const result = await readStatus(env, async (url, options) => {
    const { pathname, search } = new URL(url)
    const path = decodeURIComponent(pathname + search)
    const claim = JSON.parse(Buffer.from(options.headers.Authorization.split('.')[1], 'base64url'))
    assert.deepEqual(claim.scope, ['GET ' + path])
    assert.equal(options.method, 'GET')
    lookups.push(path)
    const reply = replies.shift()
    return reply === 500 ? new Response('private response', { status: 500 }) : Response.json(reply)
  })
  assert.equal(result, 'NOT_FOUND')
  assert.equal(lookups[1], '/v1/apps?filter[bundleId]=com.chenghao.trainlog')
  assert.equal(lookups[3], '/v1/apps/123/buildUploads?filter[cfBundleVersion]=10')
  assert.deepEqual(warn.mock.calls.map(call => call.arguments), [['Apple apps HTTP 500'], ['Apple buildUploads HTTP 500']])
})

test('unavailable uploads and an empty builds list cannot confirm a missing upload', async t => {
  t.mock.method(console, 'warn', () => {})
  for (const [data, expected] of [
    [[], 'UPLOAD_UNKNOWN_NO_BUILD'],
    [[build], 'VALID_INTERNAL_ONLY'],
    [[{ ...build, attributes: { ...build.attributes, processingState: 'PROCESSING' } }], 'PROCESSING'],
    [[{ ...build, attributes: { ...build.attributes, expired: true } }], 'EXPIRED']
  ]) {
    const replies = [app, 500, 503, { data }]
    const result = await readStatus(env, async (url, options) => {
      if (replies.length === 1) {
        const { pathname, searchParams } = new URL(url)
        assert.equal(pathname, '/v1/builds')
        assert.equal(searchParams.get('filter[app]'), '123')
        assert.equal(searchParams.get('filter[version]'), '10')
        assert.equal(options.method, 'GET')
      }
      const reply = replies.shift()
      return typeof reply === 'number' ? new Response(null, { status: reply }) : Response.json(reply)
    })
    assert.equal(result, expected)
    assert.equal(replies.length, 0)
  }
})

test('do not retry denied or malformed responses or disclose their contents', async () => {
  for (const response of [new Response('private response', { status: 403 }), Response.json({ errors: ['private response'] })]) {
    let calls = 0
    await assert.rejects(readStatus(env, async () => {
      calls++
      return response
    }), /^(Error: )?(Apple apps HTTP 403|Invalid Apple response)$/)
    assert.equal(calls, 1)
  }
})

test('after buildUploads denies access only check the scoped build list', async t => {
  const warn = t.mock.method(console, 'warn', () => {})
  for (const errors of [[403], [500, 403]]) {
    const replies = [app, ...errors, 500, { data: [] }]
    const paths = []
    const status = await readStatus(env, async (url, options) => {
      const path = new URL(url)
      paths.push(path.pathname)
      if (path.pathname === '/v1/builds') {
        const claim = JSON.parse(Buffer.from(options.headers.Authorization.split('.')[1], 'base64url'))
        assert.deepEqual(claim.scope, ['GET ' + path.pathname + decodeURIComponent(path.search)])
        assert.equal(path.searchParams.get('filter[app]'), '123')
        assert.equal(path.searchParams.get('filter[version]'), '10')
      }
      const reply = replies.shift()
      return typeof reply === 'number' ? new Response('private response', { status: reply }) : Response.json(reply)
    })
    assert.deepEqual(paths, ['/v1/apps', ...errors.map(() => '/v1/apps/123/buildUploads'), '/v1/builds', '/v1/builds'])
    assert.equal(status, 'UPLOAD_UNKNOWN_NO_BUILD')
  }
  assert.equal(warn.mock.calls.filter(call => call.arguments[0] === 'Apple buildUploads HTTP 403').length, 2)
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
