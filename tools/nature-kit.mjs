// 자연 모델 묶음(assets/nature/kit.glb)과 텍스처를 만든다.
// 원본: Quaternius "Stylized Nature MegaKit" (CC0, https://quaternius.com/packs/stylizednaturemegakit.html)
// 쓰는 법: npm i --no-save @gltf-transform/core @gltf-transform/extensions @gltf-transform/functions meshoptimizer sharp
//          node tools/nature-kit.mjs <MegaKit glTF 폴더> assets/nature <Stylized Nature Pack 폴더>
//       야자수(palms.glb)는 같은 제작자의 "Stylized Nature Pack"(CC0)에서 온다
// 휴대폰에서 가볍도록 줄기는 면을 줄이고, 먼 나무(Far*)는 잎 장수도 줄인다. 재질은 게임 안에서 입힌다(NatureLooks).
import { Document, NodeIO } from '@gltf-transform/core'
import { ALL_EXTENSIONS } from '@gltf-transform/extensions'
import { weldPrimitive } from '@gltf-transform/functions'
import { MeshoptSimplifier } from 'meshoptimizer'
import sharp from 'sharp'
import fs from 'node:fs'

const [src, out, palmSrc] = process.argv.slice(2)
MeshoptSimplifier.useExperimentalFeatures = true
await MeshoptSimplifier.ready
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS)
function newKit(name) {
  const doc = new Document()
  const buffer = doc.createBuffer()
  const scene = doc.createScene(name)
  const material = doc.createMaterial('Plain').setDoubleSided(true)
  return {
    doc,
    add(id, d) {
      const acc = (type, arr) => doc.createAccessor().setType(type).setArray(arr).setBuffer(buffer)
      const p = doc.createPrimitive().setMaterial(material)
        .setIndices(acc('SCALAR', new Uint16Array(d.idx)))
        .setAttribute('POSITION', acc('VEC3', new Float32Array(d.pos)))
        .setAttribute('NORMAL', acc('VEC3', new Float32Array(d.normal)))
        .setAttribute('TEXCOORD_0', acc('VEC2', new Float32Array(d.uv)))
      scene.addChild(doc.createNode(id).setMesh(doc.createMesh(id).addPrimitive(p)))
      console.log(id, d.idx.length / 3)
    },
  }
}
const kit = newKit('NatureKit')

// 이름, 원본, 줄기 삼각형 수, 잎 덩어리 중 남길 비율(1 = 전부)
const MODELS = [
  ['Tree1', 'CommonTree_1', 650, 1],
  ['Tree2', 'CommonTree_2', 650, 1],
  ['Tree3', 'CommonTree_5', 650, 1],
  ['FarTree1', 'CommonTree_5', 110, 0.22],
  ['FarTree2', 'CommonTree_2', 110, 0.22],
  ['FarPine', 'Pine_5', 90, 0.3],
  ['Bush', 'Bush_Common', 0, 1],
  ['Rock1', 'Rock_Medium_1', 0, 1],
  ['Rock2', 'Rock_Medium_2', 0, 1],
  ['Rock3', 'Rock_Medium_3', 0, 1],
]

function smoothNormals(pos, idx) {
  const sum = new Map()
  const key = (i) => [0, 1, 2].map((a) => pos[i * 3 + a].toFixed(4)).join()
  for (let t = 0; t < idx.length; t += 3) {
    const [a, b, c] = [idx[t], idx[t + 1], idx[t + 2]]
    const u = [0, 1, 2].map((q) => pos[b * 3 + q] - pos[a * 3 + q])
    const v = [0, 1, 2].map((q) => pos[c * 3 + q] - pos[a * 3 + q])
    const n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    for (const i of [a, b, c]) {
      const m = sum.get(key(i)) ?? [0, 0, 0]
      n.forEach((x, q) => (m[q] += x))
      sum.set(key(i), m)
    }
  }
  const normal = new Float32Array(pos.length)
  for (let i = 0; i < pos.length / 3; i++) {
    const m = sum.get(key(i)) ?? [0, 1, 0]
    const l = Math.hypot(...m) || 1
    m.forEach((x, q) => (normal[i * 3 + q] = x / l))
  }
  return normal
}

function simplifyBark(prim, target) {
  prim.setAttribute('COLOR_0', null).setAttribute('NORMAL', null)
  weldPrimitive(prim, {})
  const pos = new Float32Array(prim.getAttribute('POSITION').getArray())
  const uv = new Float32Array(prim.getAttribute('TEXCOORD_0').getArray())
  const idx = new Uint32Array(prim.getIndices().getArray())
  const [res] = MeshoptSimplifier.simplifyWithAttributes(
    idx, pos, 3, uv, 2, [0.05, 0.05], null, Math.min(target * 3, idx.length), 0.2, ['Permissive'])
  return { pos, uv, idx: res, normal: smoothNormals(pos, res) }
}

// 이어진 잎 덩어리 단위로 솎아 내고, 남은 덩어리를 키워 빈틈을 메운다
function thinLeaves(prim, keep) {
  const get = (n) => new Float32Array(prim.getAttribute(n).getArray())
  const data = { pos: get('POSITION'), normal: get('NORMAL'), uv: get('TEXCOORD_0'), idx: new Uint32Array(prim.getIndices().getArray()) }
  if (keep >= 1) return data
  const parent = Array.from({ length: data.pos.length / 3 }, (_, i) => i)
  const find = (i) => { while (parent[i] !== i) i = parent[i] = parent[parent[i]]; return i }
  for (let t = 0; t < data.idx.length; t += 3) {
    parent[find(data.idx[t + 1])] = find(data.idx[t])
    parent[find(data.idx[t + 2])] = find(data.idx[t])
  }
  const groups = new Map()
  for (let t = 0; t < data.idx.length; t += 3) {
    const r = find(data.idx[t])
    if (!groups.has(r)) groups.set(r, [])
    groups.get(r).push(data.idx[t], data.idx[t + 1], data.idx[t + 2])
  }
  const kept = []
  const scale = Math.min(1.9, Math.sqrt(1 / keep) * 0.88)
  let credit = 0
  for (const tris of groups.values()) {
    credit += keep
    if (credit < 1) continue
    credit -= 1
    const verts = [...new Set(tris)]
    const c = [0, 1, 2].map((a) => verts.reduce((s, v) => s + data.pos[v * 3 + a], 0) / verts.length)
    for (const v of verts) for (let a = 0; a < 3; a++) data.pos[v * 3 + a] = c[a] + (data.pos[v * 3 + a] - c[a]) * scale
    kept.push(...tris)
  }
  console.log(`   잎 덩어리 ${groups.size}개`)
  data.idx = new Uint32Array(kept)
  return data
}

function compact({ pos, uv, normal, idx }) {
  const map = new Map()
  const o = { pos: [], uv: [], normal: [], idx: [] }
  for (const i of idx) {
    if (!map.has(i)) {
      map.set(i, map.size)
      o.pos.push(...pos.subarray(i * 3, i * 3 + 3))
      o.normal.push(...normal.subarray(i * 3, i * 3 + 3))
      o.uv.push(...uv.subarray(i * 2, i * 2 + 2))
    }
    o.idx.push(map.get(i))
  }
  return o
}

for (const [name, file, bark, leaves] of MODELS) {
  const doc = await io.read(`${src}/${file}.gltf`)
  for (const mesh of doc.getRoot().listMeshes()) for (const prim of mesh.listPrimitives()) {
    const kind = prim.getMaterial().getName()
    const part = kind.startsWith('Bark') ? '_Bark' : bark > 0 ? '_Leaves' : ''
    const d = compact(part === '_Bark' ? simplifyBark(prim, bark) : thinLeaves(prim, leaves))
    kit.add(name + part, d)
  }
}
await io.write(`${out}/kit.glb`, kit.doc)

// 야자수: 원본이 이미 가벼워서(470면 안쪽) 그대로 옮긴다. OBJ → GLB
const palms = newKit('PalmKit')
for (const [name, file] of [['Palm1', 'PalmTree_1'], ['Palm2', 'PalmTree_3']]) {
  const v = [], vt = [], vn = [], parts = {}
  let part
  for (const line of fs.readFileSync(`${palmSrc}/OBJ/${file}.obj`, 'utf8').split('\n')) {
    const [key, ...rest] = line.trim().split(/\s+/)
    if (key === 'v') v.push(rest.map(Number))
    else if (key === 'vt') vt.push(rest.map(Number))
    else if (key === 'vn') vn.push(rest.map(Number))
    else if (key === 'usemtl') part = parts[rest[0].includes('Leaves') ? '_Leaves' : '_Bark'] ??= { pos: [], uv: [], normal: [], idx: [], seen: new Map() }
    else if (key === 'f') {
      const ids = rest.map((ref) => {
        if (!part.seen.has(ref)) {
          const [a, b, c] = ref.split('/').map((n) => Number(n) - 1)
          part.seen.set(ref, part.seen.size)
          part.pos.push(...v[a])
          part.uv.push(vt[b][0], 1 - vt[b][1])
          part.normal.push(...vn[c])
        }
        return part.seen.get(ref)
      })
      for (let i = 1; i < ids.length - 1; i++) part.idx.push(ids[0], ids[i], ids[i + 1])
    }
  }
  for (const id in parts) palms.add(name + id, parts[id])
}
await io.write(`${out}/palms.glb`, palms.doc)

// 텍스처: 잎은 흰색 그대로(게임에서 색을 입힘), 줄기·바위는 밝기를 맞춰 굽는다
const png = (n) => sharp(`${src}/${n}.png`)
await png('Leaves_NormalTree').resize(512, 512).png().toFile(`${out}/leaves.png`)
await png('Leaf_Pine').resize(512, 512).png().toFile(`${out}/needles.png`)
await png('Bark_NormalTree').removeAlpha().resize(512, 512).linear([0.73, 0.74, 0.62], [0, 0, 0]).png().toFile(`${out}/bark.png`)
await png('Rocks_Diffuse').removeAlpha().resize(1024, 1024).linear([1.42, 1.38, 1.35], [0, 0, 0]).png().toFile(`${out}/rock.png`)
await sharp(`${palmSrc}/glTF/PalmTree_Leaves.png`).resize(512, 512).png().toFile(`${out}/palm_leaves.png`)
await sharp(`${palmSrc}/glTF/PalmTree_Trunk.jpg`).resize(512, 512).png().toFile(`${out}/palm_bark.png`)
