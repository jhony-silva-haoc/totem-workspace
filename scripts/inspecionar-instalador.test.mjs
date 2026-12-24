import assert from 'node:assert/strict'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { describe, it } from 'node:test'
import { analisar, classificarHost, inspecionar, lerAsar, mascarar } from './inspecionar-instalador.mjs'

const pacote = JSON.stringify({ name: 'app-teste', version: '1.2.3' })

function criarAsar(conteudos) {
  const files = {}
  let offset = 0
  for (const [nome, texto] of Object.entries(conteudos)) {
    const size = Buffer.byteLength(texto)
    files[nome] = { size, offset: String(offset) }
    offset += size
  }
  const json = Buffer.from(JSON.stringify({ files }))
  const alinhado = Math.ceil(json.length / 4) * 4
  const cabecalho = Buffer.alloc(16 + alinhado)
  cabecalho.writeUInt32LE(4, 0)
  cabecalho.writeUInt32LE(8 + alinhado, 4)
  cabecalho.writeUInt32LE(4 + alinhado, 8)
  cabecalho.writeUInt32LE(json.length, 12)
  json.copy(cabecalho, 16)
  return Buffer.concat([cabecalho, Buffer.from(Object.values(conteudos).join(''))])
}

const comUrl = (...urls) => new Map([['package.json', pacote], ['app.js', urls.map((u) => `x("${u}")`).join(';')]])

describe('inspecionar-instalador', () => {
  it('reads files from an asar archive', () => {
    const arquivos = lerAsar(criarAsar({ 'package.json': pacote, 'app.js': 'olá' }))
    assert.equal(arquivos.get('package.json'), pacote)
    assert.equal(arquivos.get('app.js'), 'olá')
  })

  for (const [host, esperado] of [
    ['api-totem-pa.haoc.net', 'PROD'], ['api-totem-padev.haoc.net', 'DEV'],
    ['api-totem-stage.haoc.com.br', 'STAGE'], ['localhost', 'LOCAL'], ['api-totem-padevhaoc.net', 'SUSPEITO'],
  ]) it(`classifies ${host} as ${esperado}`, () => assert.equal(classificarHost(host), esperado))

  it('reports version, environment and masked secrets', () => {
    const r = analisar(new Map([['package.json', pacote],
      ['app.js', '{VUE_APP_BACKEND_URL:"http://api.haoc.net/api",VUE_APP_TOKEN:"segredo-falso"}']]), null)
    assert.equal(r.versao, '1.2.3')
    assert.equal(r.ambiente, 'PROD')
    assert.deepEqual(r.envs[0], ['VUE_APP_BACKEND_URL', 'http://api.haoc.net/api'])
    assert.ok(!JSON.stringify(r).includes('segredo-falso'))
  })

  it('flags mixed environments', () => {
    assert.equal(analisar(comUrl('http://a.haoc.net', 'http://bdev.haoc.net'), null).ambiente, 'MISTO (DEV + PROD)')
  })

  it('flags mistyped domains', () => {
    assert.deepEqual(analisar(comUrl('http://apidevhaoc.net/api'), null).suspeitas, ['http://apidevhaoc.net/api'])
  })

  it('uses a remote appURL instead of the bundled URLs', () => {
    const r = analisar(comUrl('http://a.haoc.net'), { appURL: 'https://totemdev.haoc.com.br' })
    assert.equal(r.ambiente, 'DEV')
    assert.equal(r.telaRemota, true)
  })

  it('distinguishes empty values and hides URLs with credentials', () => {
    assert.equal(mascarar('VUE_APP_TOKEN', ''), '(vazio)')
    assert.match(mascarar('VITE_API', 'https://u:p@x.haoc.net'), /oculto/)
  })

  it('handles a package without URLs', () => {
    assert.equal(analisar(new Map([['package.json', pacote]]), null).ambiente, 'NÃO IDENTIFICADO')
  })

  it('inspects an installed app folder', () => {
    const pasta = mkdtempSync(join(tmpdir(), 'totem-teste-'))
    try {
      mkdirSync(join(pasta, 'resources'))
      writeFileSync(join(pasta, 'resources', 'app.asar'), criarAsar({ 'package.json': pacote }))
      writeFileSync(join(pasta, 'settings.json'), '{"appURL":"https://totem.haoc.com.br"}')
      assert.equal(inspecionar(pasta).ambiente, 'PROD')
    } finally {
      rmSync(pasta, { recursive: true, force: true })
    }
  })

  it('fails clearly when the path does not exist', () => {
    assert.throws(() => inspecionar('/nao/existe.exe'), /não encontrado/)
  })
})
