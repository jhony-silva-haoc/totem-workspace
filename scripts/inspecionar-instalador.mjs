#!/usr/bin/env node
/**
 * Mostra versão, ambiente e URLs embutidas em um instalador do totem (app_totem ou app_totem-pa).
 * Somente leitura: não executa o instalador nem acessa a rede. Valores de segredos nunca são exibidos.
 *
 * Uso: node scripts/inspecionar-instalador.mjs <instalador.exe | app.asar | pasta do app instalado>
 */
import { spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, realpathSync, rmSync, statSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const WORKSPACE = join(dirname(fileURLToPath(import.meta.url)), '..')
const DOMINIO_VALIDO = /\.haoc\.(net|com\.br)$/

/** Lê os arquivos de texto do app.asar (cabeçalho JSON + conteúdos concatenados), sem node_modules. */
export function lerAsar(buffer) {
  const tamanhoCabecalho = buffer.readUInt32LE(4)
  const cabecalho = JSON.parse(buffer.toString('utf8', 16, 16 + buffer.readUInt32LE(12)))
  const inicio = 8 + tamanhoCabecalho
  const arquivos = new Map()

  const percorrer = (no, prefixo) => {
    for (const [nome, item] of Object.entries(no.files)) {
      const caminho = prefixo + nome
      if (item.files) {
        if (nome !== 'node_modules') percorrer(item, `${caminho}/`)
      } else if (/\.(js|cjs|mjs|json|html)$/.test(nome) && item.offset !== undefined) {
        const de = inicio + Number(item.offset)
        arquivos.set(caminho, buffer.toString('utf8', de, de + item.size))
      }
    }
  }
  percorrer(cabecalho, '')
  return arquivos
}

/** Classifica pelo nome do host. É inferência pela convenção de nomes, não consulta ao servidor. */
export function classificarHost(host) {
  if (/^(localhost|127\.0\.0\.1)$/.test(host)) return 'LOCAL'
  if (!DOMINIO_VALIDO.test(host)) return 'SUSPEITO'
  const nome = host.split('.')[0]
  if (/dev$/.test(nome)) return 'DEV'
  if (/(stage|homol|hml)$/.test(nome)) return 'STAGE'
  return 'PROD'
}

export function analisar(arquivos, settings) {
  const pacote = JSON.parse(arquivos.get('package.json') ?? '{}')
  const envs = new Map()
  const urls = new Set()

  for (const [caminho, texto] of arquivos) {
    if (!/\.(js|cjs|mjs)$/.test(caminho)) continue
    for (const [, nome, valor] of texto.matchAll(/\b((?:VUE_APP|VITE)_[A-Z0-9_]+)"?:\s*"([^"]*)"/g)) {
      if (!envs.has(nome)) envs.set(nome, new Set())
      envs.get(nome).add(valor)
    }
    for (const [url] of texto.matchAll(/https?:\/\/[\w.-]*haoc\.(?:net|com\.br)(?::\d+)?[\w./-]*/g)) urls.add(url)
  }

  const appURL = settings?.appURL ?? null
  // Com appURL http(s), a tela vem do site: quem define o ambiente é ele, não o pacote.
  const telaRemota = /^https?:/.test(appURL ?? '')
  const fontes = telaRemota ? [appURL] : [...urls]
  const ambientes = new Set(fontes.map((url) => classificarHost(new URL(url).hostname)))
  const suspeitas = [...urls, ...(telaRemota ? [appURL] : [])]
    .filter((url) => classificarHost(new URL(url).hostname) === 'SUSPEITO')
  ambientes.delete('SUSPEITO')

  return {
    nome: pacote.name ?? '?',
    versao: pacote.version ?? '?',
    ambiente: ambientes.size === 0 ? 'NÃO IDENTIFICADO'
      : ambientes.size === 1 ? [...ambientes][0]
        : `MISTO (${[...ambientes].sort().join(' + ')})`,
    envs: [...envs].sort(([a], [b]) => a.localeCompare(b))
      .map(([nome, valores]) => [nome, [...valores].map((valor) => mascarar(nome, valor)).join(' | ')]),
    urls: [...urls].sort(),
    appURL,
    telaRemota,
    suspeitas,
  }
}

/** Só mostra o que é sabidamente público: URLs sem credencial/query. O resto vira "preenchido". */
export function mascarar(nome, valor) {
  if (valor === '') return '(vazio)'
  const segredo = /TOKEN|SECRET|PASS|SENHA|KEY|WEBHOOK/.test(nome)
  if (!segredo && /^https?:\/\/[^@?#\s]+$/.test(valor)) return valor
  return '(preenchido, valor oculto)'
}

function localizar7z() {
  const candidatos = ['7z', '7za', join(WORKSPACE, 'app_totem-pa/node_modules/7zip-bin/linux/x64/7za')]
  const achado = candidatos.find((comando) => !spawnSync(comando, ['i']).error)
  if (!achado) throw new Error('7-Zip não encontrado. Rode "npm install" no app_totem-pa ou instale o 7z.')
  return achado
}

function extrair(instalador, destino) {
  const comando = localizar7z()
  const rodar = (arquivo, ...nomes) =>
    spawnSync(comando, ['e', '-y', `-o${destino}`, arquivo, ...nomes], { encoding: 'utf8' })

  rodar(instalador, 'resources/app.asar', 'settings.json')
  if (existsSync(join(destino, 'app.asar'))) return
  // Alguns instaladores NSIS guardam o app em um .7z interno.
  rodar(instalador, '-r', 'app-64.7z')
  const interno = join(destino, 'app-64.7z')
  if (existsSync(interno)) rodar(interno, 'resources/app.asar', 'settings.json')
  if (!existsSync(join(destino, 'app.asar'))) throw new Error('app.asar não encontrado: não parece um instalador do totem.')
}

export function inspecionar(alvo) {
  if (!existsSync(alvo)) throw new Error(`Caminho não encontrado: ${alvo}`)
  let temporaria
  try {
    let asar = alvo
    let settings = join(dirname(alvo), '..', 'settings.json')
    if (statSync(alvo).isDirectory()) {
      asar = join(alvo, 'resources', 'app.asar')
      settings = join(alvo, 'settings.json')
    } else if (/\.exe$/i.test(alvo)) {
      temporaria = mkdtempSync(join(tmpdir(), 'totem-instalador-'))
      extrair(alvo, temporaria)
      asar = join(temporaria, 'app.asar')
      settings = join(temporaria, 'settings.json')
    }
    if (!existsSync(asar)) throw new Error(`app.asar não encontrado em: ${asar}`)
    return analisar(lerAsar(readFileSync(asar)),
      existsSync(settings) ? JSON.parse(readFileSync(settings, 'utf8')) : null)
  } finally {
    if (temporaria) rmSync(temporaria, { recursive: true, force: true })
  }
}

function imprimir(r) {
  console.log(`App:      ${r.nome}\nVersão:   ${r.versao}\nAmbiente: ${r.ambiente} (inferido pelo nome dos hosts)`)
  if (r.appURL) console.log(`appURL:   ${r.appURL}`)
  if (r.telaRemota) {
    console.log('\nATENÇÃO: a tela é carregada do site acima. As URLs de API em uso são as do deploy web;')
    console.log('as listadas abaixo estão no pacote, mas não são usadas.')
  }
  console.log('\nVariáveis embutidas:')
  if (!r.envs.length) console.log('  (nenhuma com nome preservado; veja as URLs)')
  for (const [nome, valor] of r.envs) console.log(`  ${nome} = ${valor}`)
  console.log('\nURLs do hospital no código:')
  for (const url of r.urls) console.log(`  ${url}`)
  if (!r.urls.length) console.log('  (nenhuma)')
  for (const url of r.suspeitas) console.log(`\nATENÇÃO: domínio suspeito, possível erro de digitação: ${url}`)
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const alvo = process.argv[2]
  if (!alvo) {
    console.error('Uso: node scripts/inspecionar-instalador.mjs <instalador.exe | app.asar | pasta do app instalado>')
    process.exit(2)
  }
  try {
    imprimir(inspecionar(alvo))
  } catch (erro) {
    console.error(`Erro: ${erro.message}`)
    process.exit(1)
  }
}
