function siteLanguage() {
  const choice = new URLSearchParams(location.search).get('lang')
  if (choice === 'en' || choice === 'ru') return choice

  // Browsers expose a default locale, which may differ from the OS language.
  try {
    const locale = Intl.DateTimeFormat().resolvedOptions().locale
    return /^ru(?:-|$)/i.test(locale) ? 'ru' : 'en'
  } catch {
    return 'en'
  }
}

const ru = siteLanguage() === 'ru'
document.documentElement.lang = ru ? 'ru' : 'en'
if (ru) {
  document.title = 'Display Studio — Управление мониторами MSI на Mac, Linux и Android'
  document.querySelector('meta[name="description"]').content = 'Настраивайте мониторы MSI на macOS, Linux и Android. Выбирайте игровые режимы и сохраняйте профили. Для других марок доступны базовые настройки через DDC/CI.'
  document.querySelectorAll('[data-ru]').forEach(el => { el.textContent = el.dataset.ru })
  document.querySelectorAll('[data-shot]').forEach(el => {
    el.src = el.dataset.shot + '-ru.png'
    el.alt = el.dataset.alt
  })
}
const toggle = document.querySelector('#language')
toggle.textContent = ru ? 'EN' : 'RU'
toggle.onclick = () => {
  const url = new URL(location.href)
  url.searchParams.set('lang', ru ? 'en' : 'ru')
  location.assign(url)
}

async function downloads() {
  const response = await fetch('releases.json', {cache:'no-cache'})
  if (!response.ok) return
  const releases = await response.json()
  const android = releases.stable?.android ? releases.stable : releases.beta
  if (android?.android) {
    const apk = document.querySelector('#android-apk')
    apk.href = android.android
    apk.textContent = (ru ? 'Скачать APK · ' : 'Download APK · ') + android.version
    document.querySelector('#android-notes').href = 'https://github.com/VitalyArt/Display-Studio/releases/tag/' + android.version
  }
  for (const channel of ['stable', 'beta']) {
    const data = releases[channel]
    if (!data) continue
    const row = document.createElement('div')
    const title = document.createElement('strong')
    title.textContent = data.version + ' · ' + (channel === 'beta' ? 'Public Beta' : 'Stable')
    row.append(title,document.createElement('br'))
    for (const [key, label] of Object.entries({android:'Android · APK',mac:'macOS · Apple silicon',deb_amd64:'Linux DEB · amd64',deb_arm64:'Linux DEB · arm64',x64:'Linux CLI · x86_64',arm:'Linux CLI · ARM64',checksum:'SHA-256'})) {
      if (!data[key]) continue
      const link = document.createElement('a')
      link.textContent = label
      link.href = data[key]
      row.append(link)
    }
    document.querySelector('#assets').append(row)
  }
}
downloads().catch(() => console.warn('Release data temporarily unavailable'))
