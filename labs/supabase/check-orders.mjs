import assert from 'node:assert/strict'
import { createClient } from '@supabase/supabase-js'

const { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, LINZHOU_PASSWORD, CHENHE_PASSWORD } = process.env
if (!SUPABASE_URL || !SUPABASE_PUBLISHABLE_KEY?.startsWith('sb_publishable_') ||
    !LINZHOU_PASSWORD || !CHENHE_PASSWORD) {
  throw new Error('请在实验环境文件中填写项目 URL、publishable key 和两位练习买家的密码。')
}

function newClient() {
  return createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  })
}

async function signIn(email, password) {
  const client = newClient()
  const { error } = await client.auth.signInWithPassword({ email, password })
  if (error) throw new Error(email + ' 登录失败。' + error.message)
  return client
}

function orders(client) {
  return client.from('course_order_receipts')
    .select('id::text,status,total_cents::text')
    .order('id')
}

async function read(request) {
  const { data, error } = await request
  if (error) throw new Error(error.code + ' ' + error.message)
  return data
}

async function expectPermissionDenied(request, expectedStatus, label) {
  const { status, error } = await request
  assert.equal(status, expectedStatus, label + '应返回 HTTP ' + expectedStatus + '，实际为 ' + status)
  assert.equal(error?.code, '42501', label + '应返回数据库权限错误 42501')
  console.log(label, 'HTTP', status, '/', error.code)
}

await expectPermissionDenied(orders(newClient()), 401, '未登录查询')

const lin = await signIn('linzhou@example.com', LINZHOU_PASSWORD)
const chen = await signIn('chenhe@example.com', CHENHE_PASSWORD)
const linOrders = await read(orders(lin))
const chenOrders = await read(orders(chen))
assert.deepEqual(linOrders, [
  { id: '1001', status: 'paid', total_cents: '10000' },
  { id: '1002', status: 'pending_payment', total_cents: '3500' },
])
assert.deepEqual(chenOrders, [{ id: '1003', status: 'cancelled', total_cents: '4000' }])
console.log('林舟', linOrders.map(row => row.id).join('、'))
console.log('陈禾', chenOrders.map(row => row.id).join('、'))

const otherOrder = await orders(lin).eq('id', '1003')
assert.equal(otherOrder.status, 200, otherOrder.error?.message)
assert.deepEqual(otherOrder.data, [])
console.log('林舟查 1003', 'HTTP', otherOrder.status, otherOrder.data)

await expectPermissionDenied(
  lin.from('course_order_receipts').select('buyer_id'),
  403,
  '买家读取归属列',
)

// 主键不可为空。即使授权配错，这次请求也匹配零行。
await expectPermissionDenied(
  lin.from('course_order_receipts').update({ total_cents: 1 }).is('id', null),
  403,
  '买家修改金额',
)
