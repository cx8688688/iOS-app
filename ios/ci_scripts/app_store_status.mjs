import { createPrivateKey, sign } from 'node:crypto'
import { fileURLToPath } from 'node:url'

const bundle = 'com.chenghao.trainlog'
const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url')

export async function readStatus(env, request = fetch) {
  const build = env.VIGOR_BUILD?.trim() ?? ''
  const kid = env.ASC_KEY_ID?.trim() ?? ''
  const iss = env.ASC_ISSUER_ID?.trim() ?? ''
  if (!/^[1-9]\d{0,3}$/.test(build)) throw Error('Invalid build number')
  if (!/^[A-Z0-9]{10}$/.test(kid)) throw Error('Invalid ASC_KEY_ID')
  if (!/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(iss)) throw Error('Invalid ASC_ISSUER_ID')
  let key
  try {
    key = createPrivateKey(Buffer.from(env.ASC_PRIVATE_KEY_BASE64, 'base64'))
    if (key.asymmetricKeyDetails?.namedCurve !== 'prime256v1') throw Error()
  } catch {
    throw Error('Invalid ASC_PRIVATE_KEY_BASE64')
  }

  async function get(path) {
    const now = Math.floor(Date.now() / 1000)
    const header = encode({ alg: 'ES256', kid, typ: 'JWT' })
    const payload = encode({ iss, iat: now - 5, exp: now + 120, aud: 'appstoreconnect-v1', scope: ['GET ' + path] })
    const message = header + '.' + payload
    const signature = sign('sha256', Buffer.from(message), { key, dsaEncoding: 'ieee-p1363' })
    const response = await request('https://api.appstoreconnect.apple.com' + path, {
      method: 'GET', redirect: 'error', signal: AbortSignal.timeout(20000),
      headers: { Authorization: 'Bearer ' + message + '.' + signature.toString('base64url') }
    })
    if (!response.ok) throw Error('Apple HTTP ' + response.status)
    return response.json()
  }

  const apps = await get('/v1/apps?filter[bundleId]=' + bundle + '&fields[apps]=bundleId')
  const app = apps.data[0]
  if (apps.data.length !== 1 || app.attributes.bundleId !== bundle || !/^\d+$/.test(app.id)) {
    throw Error('Vigor app record not matched')
  }
  const result = await get('/v1/apps/' + app.id + '/buildUploads?filter[cfBundleVersion]=' + build +
    '&include=build&fields[builds]=version,processingState,buildAudienceType,expired')
  if (result.data.length === 0) return 'NOT_FOUND'
  if (result.data.length !== 1 || result.data[0].attributes.cfBundleVersion !== build) {
    throw Error('Ambiguous build response')
  }
  const upload = result.data[0]
  const state = upload.attributes.state?.state ?? upload.attributes.state
  const id = upload.relationships?.build?.data?.id
  const info = result.included?.find(item => item.type === 'builds' && item.id === id)?.attributes
  if (state === 'FAILED' || ['FAILED', 'INVALID'].includes(info?.processingState)) return 'FAILED'
  if (state === 'COMPLETE' && id && info?.version === build && info.processingState === 'VALID') {
    if (info.expired) return 'EXPIRED'
    return info.expired === false && info.buildAudienceType === 'INTERNAL_ONLY' ? 'VALID_INTERNAL_ONLY' : 'CHECK_AUDIENCE'
  }
  return ['AWAITING_UPLOAD', 'PROCESSING', 'COMPLETE'].includes(state) ? state : 'CHECK_APP_STORE_CONNECT'
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    console.log('Apple upload status: ' + await readStatus(process.env))
  } catch (error) {
    const safe = /^(Invalid (build number|ASC_KEY_ID|ASC_ISSUER_ID|ASC_PRIVATE_KEY_BASE64)|Apple HTTP \d{3}|Vigor app record not matched|Ambiguous build response)$/
    console.error(safe.test(error.message) ? error.message : 'Apple status request failed. Private diagnostics suppressed.')
    process.exitCode = 1
  }
}
