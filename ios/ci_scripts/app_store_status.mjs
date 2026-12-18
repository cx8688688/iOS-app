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

  async function get(stage, query, extra = '') {
    const path = query + extra
    const now = Math.floor(Date.now() / 1000)
    const header = encode({ alg: 'ES256', kid, typ: 'JWT' })
    const payload = encode({ iss, iat: now - 5, exp: now + 120, aud: 'appstoreconnect-v1', scope: ['GET ' + path] })
    const message = header + '.' + payload
    const signature = sign('sha256', Buffer.from(message), { key, dsaEncoding: 'ieee-p1363' })
    const url = new URL(path, 'https://api.appstoreconnect.apple.com')
    url.search = url.searchParams.toString()
    const response = await request(url.href, {
      method: 'GET', redirect: 'error', signal: AbortSignal.timeout(20000),
      headers: { Authorization: 'Bearer ' + message + '.' + signature.toString('base64url') }
    })
    if (!response.ok) {
      const message = 'Apple ' + stage + ' HTTP ' + response.status
      const serverError = response.status >= 500 && response.status < 600
      if (serverError && extra) {
        console.warn(message)
        return get(stage, query)
      }
      if (stage === 'buildUploads' && (serverError || response.status === 403)) {
        console.warn(message)
        return null
      }
      throw Error(message)
    }
    const result = await response.json()
    if (!Array.isArray(result?.data)) throw Error('Invalid Apple response')
    return result
  }

  const appQuery = '/v1/apps?filter[bundleId]=' + bundle
  const apps = await get('apps', appQuery, '&fields[apps]=bundleId')
  const app = apps.data[0]
  if (apps.data.length !== 1 || app.attributes.bundleId !== bundle || !/^\d+$/.test(app.id)) {
    throw Error('Vigor app record not matched')
  }
  const uploadQuery = '/v1/apps/' + app.id + '/buildUploads?filter[cfBundleVersion]=' + build
  const fields = '&fields[builds]=version,processingState,buildAudienceType,expired'
  const result = await get('buildUploads', uploadQuery, '&include=build')
  if (!result) {
    const builds = await get('builds', '/v1/builds?filter[app]=' + app.id + '&filter[version]=' + build, fields)
    if (builds.data.length === 0) return 'UPLOAD_UNKNOWN_NO_BUILD'
    const item = builds.data[0]
    if (builds.data.length !== 1 || item.type !== 'builds' || item.attributes.version !== build) {
      throw Error('Ambiguous build response')
    }
    return buildStatus(item.attributes)
  }
  if (result.data.length === 0) return 'NOT_FOUND'
  if (result.data.length !== 1 || result.data[0].attributes.cfBundleVersion !== build) {
    throw Error('Ambiguous build response')
  }
  const upload = result.data[0]
  const state = upload.attributes.state?.state ?? upload.attributes.state
  const id = upload.relationships?.build?.data?.id
  const info = result.included?.find(item => item.type === 'builds' && item.id === id)?.attributes
  if (state === 'FAILED' || ['FAILED', 'INVALID'].includes(info?.processingState)) return 'FAILED'
  if (state === 'COMPLETE' && id && info?.version === build) return buildStatus(info)
  return ['AWAITING_UPLOAD', 'PROCESSING', 'COMPLETE'].includes(state) ? state : 'CHECK_APP_STORE_CONNECT'
}

function buildStatus(info) {
  if (['FAILED', 'INVALID'].includes(info.processingState)) return 'FAILED'
  if (info.processingState === 'PROCESSING') return 'PROCESSING'
  if (info.processingState !== 'VALID') return 'CHECK_APP_STORE_CONNECT'
  if (info.expired) return 'EXPIRED'
  return info.expired === false && info.buildAudienceType === 'INTERNAL_ONLY' ? 'VALID_INTERNAL_ONLY' : 'CHECK_AUDIENCE'
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    const status = await readStatus(process.env)
    console.log('Apple upload status: ' + status)
    if (process.env.GITHUB_ACTIONS === 'true') {
      console.log(`::notice title=Vigor build ${process.env.VIGOR_BUILD.trim()}::Apple upload status: ${status}`)
    }
  } catch (error) {
    const safe = /^(Invalid (build number|ASC_KEY_ID|ASC_ISSUER_ID|ASC_PRIVATE_KEY_BASE64|Apple response)|Apple (apps|buildUploads|builds) HTTP \d{3}|Vigor app record not matched|Ambiguous build response)$/
    console.error(safe.test(error.message) ? error.message : 'Apple status request failed. Private diagnostics suppressed.')
    process.exitCode = 1
  }
}
