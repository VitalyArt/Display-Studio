const ru = navigator.language.startsWith('ru')
const t = (en, russian) => ru ? russian : en
const tabs = t('Overview|Picture|Gaming|Inputs & sound|Profiles|Automation|Diagnostics',
    'Обзор|Изображение|Игры|Входы и звук|Профили|Автоматизация|Диагностика').split('|')
const names = t('Game mode|HDCR|Adaptive Sync|MPRT|FPS counter|Timer|Crosshair|Crosshair color|Optix Scope|AI Vision|Menu opacity|Information|Temperature|Response time|Night vision|Eye saver|Screen mode|PBP layout|PIP source|PBP source|Window size|Position|Red|Green|Blue|Sharpness|Contrast|Brightness|Volume|Input|KVM',
    'Игровой режим|HDCR|Adaptive Sync|MPRT|Счётчик FPS|Таймер|Прицел|Цвет прицела|Optix Scope|AI Vision|Прозрачность меню|Информация|Температура|Время отклика|Ночное видение|Защита глаз|Режим экрана|Раскладка PBP|Источник PIP|Источник PBP|Размер окна|Позиция|Красный|Зелёный|Синий|Резкость|Контрастность|Яркость|Громкость|Вход|KVM').split('|')
const translations = {'Mode 1':'Режим 1','Mode 2':'Режим 2',Off:'Выкл.',On:'Вкл.',Auto:'Авто',User:'Свой',Racing:'Гонки',White:'Белый',Red:'Красный',
    Cool:'Холодная',Normal:'Обычная',Warm:'Тёплая',Custom:'Своя',Fast:'Быстро',Fastest:'Максимум',
    Strong:'Сильно',Strongest:'Максимум',Small:'Малое',Medium:'Среднее',Large:'Большое',
    'Top left':'Слева вверху','Top right':'Справа вверху','Bottom left':'Слева внизу','Bottom right':'Справа внизу'}
const features = {}
const demo = {}
schema.forEach((f,i) => {
    f.title = names[i]
    features[f.id] = f
    demo[f.id] = f.id.startsWith('crosshair') ? 0 : Math.floor(f.max / 2)
})
Object.assign(demo,{pip:0,timer:0,game:0,brightness:46,input:3,night:0})
const templates = [
    {name:t('Work','Работа'),values:{brightness:65,contrast:52,temperature:1}},
    {name:tabs[2],values:{brightness:85,contrast:70,temperature:0,game:1}},
    {name:t('Evening','Вечер'),values:{brightness:27,eye:1,temperature:2}}
]
const $ = selector => document.querySelector(selector)
const escapeText = text => String(text).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
const button = (action,text,style='') => '<button class="'+style+'" data-action="'+action+'">'+escapeText(text)+'</button>'
const label = (f,n) => {
    if (n == null) return '—'
    const name = f.labels[n]
    if (!name) return n + (f.max === 100 ? '%' : '')
    return ru ? translations[name] || name.replace('Crosshair','Прицел') : name
}
const paths={
 screen:'M3 4H21V17H3Z M12 17V21M7 21H17',
 sun:'M12 7a5 5 0 1 0 .01 0M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1 1M18 18l1 1M5 19l1-1M18 6l1-1',
 game:'M8 6h8q4 0 5 7l1 5q-1 4-6-1H8q-5 5-6 1l1-5q1-7 5-7M6 12h5M8.5 9.5v5M16 13h.1M18 10h.1',
 cable:'M7 3h10v7l-3 3v4h-4v-4l-3-3ZM12 17v5M10 6v2M14 6v2',
 more:'M4 12h.5M12 12h.5M20 12h.5',
 sound:'M3 9h4l5-4v14l-5-4H3ZM16 9q3 3 0 6M19 6q5 6 0 12',
 contrast:'M12 3a9 9 0 1 0 .01 0M12 3v18M15 5v14M18 7v10',
 temp:'M9 14V5a3 3 0 0 1 6 0v9a5 5 0 1 1-6 0M12 9v9',
 eye:'M2 12Q12-3 22 12Q12 27 2 12M12 9a3 3 0 1 0 .01 0',
 aim:'M12 4a8 8 0 1 0 .01 0M12 1v6M12 17v6M1 12h6M17 12h6',
 profile:'M3 6h4m4 0h10M3 12h11m4 0h3M3 18h5m4 0h9M8 4h3v4H8ZM14 10h3v4h-3ZM8 16h3v4H8Z',
 clock:'M12 3a9 9 0 1 0 .01 0M12 7v5l4 2',
 log:'M2 12h5l3-8 4 16 3-8h5'}
const icon=k=>'<svg class="icon" viewBox="0 0 24 24"><path d="'+paths[k]+'"/></svg>'
const row=(a,b,cls='')=>'<div class="row '+cls+'">'+a+b+'</div>'
const title=(k,s)=>'<b>'+icon(k)+s+'</b>'
const scene=(cls='',inner='')=>'<div class="scene '+cls+'">'+inner+'</div>'
const toggle=on=>'<i class="switch '+(on?'on':'')+'"></i>'
const list=items=>'<section class="list">'+items.map(([a,b])=>row(a,'<span>'+b+'</span>','line')).join('')+'</section>'
let tab = 0, current = {}, draft = {}, log = [], profiles = [], rules = [], devices = []
let identity = '', path = '', message = '', busy = false, ticket = 0, choosing = true
let instant = false
let active = '', lastMinute = '', automatic = false
const live = () => Object.assign({},current,draft)
const persist = () => {
    if (identity) localStorage.setItem(identity,JSON.stringify({profiles,rules}))
}
let panelName = '', panelRatio = 3440/1440
let ddc = false
const connection = () => ddc ? 'DDC/CI · I²C-Tiny-USB' : 'USB HID · 1462:3fa4'
function selectDisplay(device,serial,name,ratio,isDdc=false) {
    ddc = isDdc
    panelName = name || device
    panelRatio = device ? Number(ratio) || 16/9 : 3440/1440
    path = device
    identity = path ? (serial ? 'usb:'+serial : '') : 'demo'
    const saved = JSON.parse(localStorage.getItem(identity) || '{}')
    profiles = saved.profiles || []
    rules = saved.rules || []
    active = ''
    automatic = false
    instant = false
    log = []
    current = {}
    draft = {}
    choosing = false
    tab = 0
    transfer({})
}
function record(text) {
    log.unshift({time:new Date().toLocaleTimeString(),text})
    log.length = Math.min(log.length,100)
}
function transfer(changes) {
    busy = true
    const write = Object.keys(changes).length > 0
    message = write ? t('Applying…','Применение…') : t('Reading display…','Чтение настроек…')
    render()
    ticket++
    if (path) Android.transfer(ticket,JSON.stringify(changes))
    else receive('result',[ticket,Object.assign(demo,changes),{}])
}
function receive(type,data) {
    if (type === 'connected') return selectDisplay(...data)
    if (type !== 'result') {
        if (type==='detached' && !choosing) {
            record(t('USB disconnected','Монитор отключён'))
            automatic=instant=false
            draft={}
            current={}
        }
        ticket++
        busy = false
        choosing = true
        path = identity = ''
        deviceList(type === 'denied' ? t('USB access denied','Нет доступа к USB') : t('USB disconnected','Монитор отключён'))
        return
    }
    const [id,values,errors,panel] = data
    if (id !== ticket) return
    if (ddc && panel && panel.length) {
        panelName = panel[0]
        panelRatio = Number(panel[1]) || 16/9
    }
    busy = false
    const failed = Object.keys(errors)
    const writing = Object.keys(draft).length > 0
    if (!writing) current = {}
    if (path && 'pip' in values) delete current['pbp-layout']
    Object.assign(current,values)
    draft = {}
    message = failed.length ? (writing ? t('Write unconfirmed. Refresh before retrying.','Запись не подтверждена. Обновите данные.') :
        t('Unavailable settings: ','Недоступно настроек: ')+failed.length) : ''
    if (failed.length && writing) { current = {}; active = '' }
    if (failed.length) automatic = instant = false
    record((writing ? t('Applied','Применено') : t('Read','Прочитано'))+' · '+Object.keys(values).length)
    failed.forEach(key => record((features[key] ? features[key].title : key)+' · '+errorText(errors[key])))
    render()
}
function deviceList(note='') {
    choosing = true
    $('main').scrollTop=0
    $('#device').disabled = false
    devices = JSON.parse(Android.scan())
    $('nav').innerHTML = $('footer').innerHTML = ''
    $('h1').textContent = t('Displays','Мониторы')
    $('#device').textContent = t('Scan','Поиск')
    $('#status').textContent = note
    $('#page').innerHTML = hero(t('Explore Display Studio','Знакомство с Display Studio'),'3440 × 1440 · 144 Hz')+
        '<section class="entry">'+button('demo',t('Open demo','Открыть демо'),'blue wide')+
        '<p>'+t('Connect MSI USB HID or an I²C-Tiny-USB adapter linked to the monitor’s DDC bus.','Подключите MSI по USB HID или адаптер I²C-Tiny-USB с доступом к шине DDC монитора.')+'</p>'+
        (devices.map(([device,label],i)=>button('usb-'+i,label+' · '+device)).join(' ') || t('No compatible monitor found','Совместимый монитор не найден'))+'</section>'
    if (log.length) {
        $('#page').innerHTML+='<h2 class="sectionTitle">'+tabs[6]+'</h2>'+
            list(log.map(item=>['<div>'+escapeText(item.text)+'</div>','<small>'+item.time+'</small>']))
    }
    draw(demo)
}
const landscape = new Image()
landscape.onload = () => draw(choosing ? demo : live())
landscape.src = getComputedStyle(document.body).getPropertyValue('--landscape').trim().slice(4,-1).replace(/["']/g,'')
const canvasTag = '<canvas width="860" height="360"></canvas>'
const sights = ['','⌖','╋','✛','×','⦿','⊹']
let split = 50, paused = false
function draw(v) {
    if (!landscape.naturalWidth) return
    const canvases = document.querySelectorAll('canvas')
    canvases.forEach((canvas,i)=>paint(canvas,i ? current : v))
}
function paint(canvas,v) {
    const c = canvas.getContext('2d')
    c.drawImage(landscape,0,0,860,360)
    if (v.pip) {
        const w = v.pip===2 ? 430 : 175+(v['pip-size']||0)*45
        const h = v.pip===2 ? 360 : w*.55
        const pos = v['pip-position']||0
        const x = v.pip===2 ? 430 : pos%2 ? 840-w : 20
        const y = v.pip===2 ? 0 : pos>1 ? 340-h : 20
        c.filter='hue-rotate(-35deg)'
        c.drawImage(landscape,x,y,w,h)
        c.filter='none'
        c.strokeStyle='white'
        c.lineWidth=4
        c.strokeRect(x,y,w,h)
        c.fillStyle = 'white'
        c.font = '24px sans-serif'
        const source = v.pip===2 ? 'pbp-source' : 'pip-source'
        c.fillText(label(features[source],v[source]),x+16,y+36)
    }
    if (v.crosshair) {
        c.fillStyle = ['white','#ff3030','#7fff84'][v['crosshair-color']||0]
        c.textAlign = 'center'
        c.font = '48px sans-serif'
        c.fillText(sights[v.crosshair],430,196)
    }
    c.textAlign = 'left'
    c.font = 'bold 24px sans-serif'
    c.fillStyle = 'white'
    if (v.fps) c.fillText('144 FPS',24,38)
    if (v.timer) c.fillText(v.timer*15+':00',730,38)
    if (v.info) {
        c.fillStyle = 'rgba(10,12,31,'+(.35+.12*(v['osd-opacity']||0))+')'
        c.fillRect(25,286,244,50)
        c.fillStyle = 'white'
        c.fillText(label(features.input,v.input),44,320)
    }
    if (v.temperature === 3) {
        const pixels = c.getImageData(0,0,860,360)
        const gains = ['red','green','blue'].map(key => v[key] == null ? 1 : .5+v[key]/100)
        for (let i=0;i<pixels.data.length;i+=4) {
            pixels.data[i] *= gains[0]
            pixels.data[i+1] *= gains[1]
            pixels.data[i+2] *= gains[2]
        }
        c.putImageData(pixels,0,0)
    }
    const brightness = v.brightness == null ? 50 : v.brightness
    const contrast = v.contrast == null ? 50 : v.contrast
    canvas.style.filter = 'brightness('+(.5+brightness/100+.07*(v.night||0))+') contrast('+(.5+contrast/100+(v.hdcr?.2:0))+') sepia('+(v.eye?.45:v.temperature===2?.25:0)+') saturate('+(v.game||v['ai-vision']?1.35:1)+')'
}
const more = t('More','Ещё')
const navTitles = [tabs[0],t('Picture','Картинка'),tabs[2],t('Inputs','Входы'),more]
const navIcons = ['screen','sun','game','cable','more']
const tileColors = ['', 'cold', 'warm']
function hero(name,details) {
    const v = live()
    const status = [label(features.input,v.input),'KVM '+label(features.kvm,v.kvm),'Sync '+label(features['adaptive-sync'],v['adaptive-sync'])].filter((_,i)=>v[['input','kvm','adaptive-sync'][i]]!=null)
    const profile = active ? (Object.keys(draft).length ? '◷ ' : '✓ ')+active : t('No profile','Без профиля')
    return '<div class="hero"><div class="monitor" style="aspect-ratio:'+panelRatio+';max-width:'+Math.round(240*panelRatio)+'px">'+canvasTag+'</div><div class="stand"></div><h2>'+
        escapeText(name)+'</h2><p>'+escapeText(details)+'</p>'+
        (choosing?'':'<span class="pill">'+escapeText(profile)+'</span><p>'+status.join('　·　')+'</p>')+'</div>'
}
function choice(f,n,i) {
    const id = f.id
    let text = label(f,i)
    if (text==='DisplayPort') text='DP'
    if (id==='pip' && !i) text=t('Single','Один')
    if (id==='crosshair') text=sights[i]
    if (id==='temperature') text=scene(['cold','','warm','night'][i])+text
    if (id==='game') text=scene(['','cold','warm','night','vivid'][i])+text
    return '<button data-key="'+id+'" data-value="'+i+'" aria-label="'+label(f,i)+'" aria-pressed="'+(n===i)+
        '" class="tile '+(n===i?'chosen':'')+'">'+text+'</button>'
}
function control(id) {
    const f=features[id], v=live(), n=v[id]
    const glyph={brightness:'sun',contrast:'contrast',volume:'sound',temperature:'temp',eye:'eye',game:'game',
        crosshair:'aim',input:'cable',pip:'screen'}
    const caption=glyph[id]?title(glyph[id],f.title):'<b>'+f.title+'</b>'
    const attr=' data-id="'+id+'" aria-label="'+f.title+'"'
    const locked=v.motion && ['brightness','response','adaptive-sync','hdcr','pip','ai-vision'].includes(id)
    if (n==null) return ''
    if (locked) return row(caption,'<small>'+(locked?'MPRT · '+label(f,n):t('Unavailable','Недоступно'))+'</small>','line')
    if (!f.labels.length) {
        return '<div class="control">'+row(caption,'<output>'+label(f,n)+'</output>')+
            '<input type="range" max="'+f.max+'" value="'+n+'" style="--progress:'+100*n/f.max+'%"'+attr+'></div>'
    }
    if (f.max===1 && id!=='pbp-layout') return '<label class="row line">'+caption+'<input type="checkbox"'+attr+(n?' checked':'')+'></label>'
    if (['response','night','timer','pbp-layout','pip-source','pbp-source','pip-position','pip-size'].includes(id)) {
        return row(caption,'<select'+attr+'>'+f.labels.map((_,i)=>'<option value="'+i+'"'+(i===n?' selected':'')+'>'+label(f,i)+'</option>').join('')+'</select>','line')
    }
    const target=id==='crosshair'
    const off=target?'<button data-key="crosshair" data-value="0" aria-pressed="'+(n===0)+'">'+label(f,0)+'</button>':''
    return '<div class="choices">'+row(caption,off)+'<div class="grid '+(target?'targets':id)+'">'+
        f.labels.map((_,i)=>target && !i?'':choice(f,n,i)).join('')+'</div></div>'
}
const controls = ids => {
    const rows = ids.split(' ').map(control).filter(Boolean)
    return rows.length ? '<section>'+rows.join('<hr>')+'</section>' : ''
}
function profileColor(p) {
    return tileColors[p.values.temperature===0?1:p.values.temperature===2?2:0]
}
function shelf(saved) {
    const items=saved?profiles.slice(0,3):templates
    return '<div class="grid">'+items.map((p,i)=>'<button class="tile '+(active===p.name?'chosen':'')+
        '" data-action="'+(saved?'load':'template')+'-'+i+'">'+scene(saved?profileColor(p):tileColors[i])+escapeText(p.name)+'</button>').join('')+'</div>'
}
function overview() {
    return hero(path?panelName:'MSI MAG401QR',path?connection():'3440 × 1440 · '+t('144 Hz · Demo','144 Гц · Демо'))+
        controls('brightness volume')+row('<h2>'+(profiles.length?tabs[4]:t('Templates','Шаблоны'))+'</h2>',
        button('tab-4',t('All profiles ›','Все профили ›')),'bar')+shelf(profiles.length>0)
}
function picture() {
    const compare='<div class="compare" style="--split:'+split+'%">'+canvasTag+canvasTag+
        row('<span class="pill">'+t('Before','До')+'</span>','<span class="pill">'+t('After','После')+'</span>')+
        '<i>↔</i><input aria-label="'+t('Compare','Сравнение')+'" type="range" id="split" value="'+split+'"></div>'
    return compare+controls('brightness contrast')+controls('temperature eye')+
        (ddc || live().temperature===3?controls('red green blue'):'')+controls('sharpness hdcr ai-vision')
}
function gaming() {
    return '<div class="gameScene">'+canvasTag+'<span class="plane '+(paused?'paused':'')+'">✈</span>'+
        button('pause',paused?t('▶ Play','▶ Пуск'):t('Ⅱ Pause','Ⅱ Пауза'),'pill')+'</div>'+
        controls('crosshair crosshair-color')+controls('game')+controls('adaptive-sync response motion night fps timer scope')
}
function inputs() {
    const pip=live().pip
    return controls('input kvm')+controls('volume')+(pip==null?'':'<section>'+title('screen',t('Screen mode','Режим экрана'))+
        '<div class="pipScene">'+canvasTag+'</div>'+control('pip')+'</section>')+
        (pip===1?controls('pip-source pip-position pip-size'):pip===2?controls('pbp-layout pbp-source'):'')+controls('info osd-opacity')
}
function extra() {
    return '<section>'+row(title('screen',path?(ddc?'DDC/CI':'MSI USB'):'MSI MAG401QR'),button('devices',t('Change','Сменить')))+
        '<p>'+escapeText(path||t('Demo mode','Демонстрационный режим'))+'</p></section>'+
        '<section class="list">'+['profile','clock','log'].map((k,i)=>'<button class="row line wide" data-action="tab-'+(4+i)+'">'+
        title(k,tabs[4+i])+'<span>'+[profiles.length,rules.length,''][i]+'　›</span></button>').join('')+'</section>'+
        '<h2 class="sectionTitle">'+t('Controls','Управление')+'</h2>'+
        '<section class="list"><button class="row line wide" data-action="instant" role="switch" aria-checked="'+instant+'">'+
        t('Apply immediately','Применять сразу')+toggle(instant)+'</button>'+
        button('refresh',t('Refresh readings ↻','Обновить значения ↻'),'wide')+'</section><p>'+
        t('When off, review edits before sending them to the monitor.','Когда режим выключен, изменения можно проверить перед отправкой на монитор.')+'</p>'
}
function profileList() {
    return '<p class="sectionTitle">'+escapeText(path||'MSI MAG401QR · '+t('Demo','Демо'))+'</p>'+
        profiles.map((p,i)=>{
            const desc=['brightness','temperature','game'].filter(k=>k in p.values).map(k=>label(features[k],p.values[k])).join(' · ')
            return '<section>'+row(scene('thumb '+profileColor(p)),'<div class="desc"><b>'+escapeText(p.name)+'</b><p>'+desc+'</p></div>'+
                '<details><summary aria-label="'+t('Actions','Действия')+'">•••</summary><div>'+button('rename-'+i,t('Rename','Переименовать'))+
                button('delete-'+i,t('Delete','Удалить'))+'</div></details>')+'<hr>'+
                row('<small>'+(active===p.name && !Object.keys(draft).length?t('✓ Active','✓ Активен'):t('Settings: ','Настроек: ')+Object.keys(p.values).length)+'</small>',
                button('load-'+i,t('Preview','Просмотр')))+'</section>'
        }).join('')+button('save',t('Save current settings','Сохранить текущие настройки'),'blue wide')+
        '<h2 class="sectionTitle">'+t('Templates','Шаблоны')+'</h2>'+shelf(false)
}
function automation() {
    return '<section><button class="row line wide" data-action="toggle" role="switch" aria-checked="'+automatic+'">'+
        title('clock',t('Schedule','По расписанию'))+toggle(automatic)+'</button><hr><p>'+
        t('Runs while the app is visible and this display is selected. Pending edits pause rules. Input and KVM are excluded.',
        'Правила работают, пока приложение открыто и выбран этот монитор. Правки приостанавливают расписание. Вход и KVM сохраняют свои значения.')+'</p></section>'+
        rules.map((r,i)=>'<section>'+row('<div class="desc"><b class="time">'+escapeText(r.time)+'</b><p>'+t('Daily','Ежедневно')+' · '+escapeText(r.name)+'</p></div>',
            scene('thumb '+profileColor(profiles.find(p=>p.name===r.name)))+button('remove-'+i,t('Delete','Удалить')))+'</section>').join('')+
        (profiles.length?'<section>'+row('<input type="time" id="time" value="09:00" aria-label="'+t('Time','Время')+'">',
        '<select id="profile" aria-label="'+tabs[4]+'">'+profiles.map((p,i)=>'<option value="'+i+'">'+escapeText(p.name)+'</option>').join('')+'</select>')+
        '<hr>'+button('add',t('Add rule','Добавить правило'),'blue wide')+'</section>':button('tab-4',t('Create profile','Создать профиль'),'blue wide'))
}
function errorText(error) {
    const errors={'Missing or incomplete monitor reply':'Нет ответа от монитора','Unexpected monitor reply':'Неизвестный ответ',
        'USB send failed':'Ошибка отправки USB','Write unconfirmed':'Запись не подтверждена','Value outside supported range':'Значение вне диапазона'}
    return ru && errors[error] || error
}
function diagnostics() {
    const count=Object.keys(current).length
    return '<section>'+row(title('screen',path?(ddc?'DDC/CI':'MSI USB'):'MSI MAG401QR'),'<span class="ok">'+(path?t('Connected','Подключён'):t('Demo','Демо'))+'</span>')+
        '<p>'+escapeText(path?connection()+' · '+path:t('Demo mode','Демонстрационный режим'))+'</p><hr>'+
        row('<b>'+t('Available settings','Доступно настроек')+'</b>','<b>'+count+t(' of ',' из ')+schema.length+'</b>')+
        '<div class="meter"><div style="width:'+100*count/schema.length+'%"></div></div></section><h2 class="sectionTitle">'+t('Log','Журнал')+'</h2>'+
        list(log.map(item=>['<div>'+escapeText(item.text)+'</div>','<small>'+item.time+'</small>']))+
        button('refresh',t('Read again','Повторить чтение'),'blue wide')
}
function footer() {
    const count=Object.keys(draft).length
    $('footer').innerHTML=busy || !count?'':button('discard',t('Discard','Отменить'),'gray')+
        button('apply',t('Apply','Применить')+' · '+count,'blue')
}
function render() {
    const pages=[overview,picture,gaming,inputs,profileList,automation,diagnostics,extra]
    const main=$('main')
    const scroll=main.scrollTop
    $('#device').textContent=tab>=4 && tab<=6?'‹ '+more:path?(ddc?'DDC/CI ▾':'MSI USB ▾'):t('Demo ▾','Демо ▾')
    $('nav').innerHTML=navTitles.map((name,i)=>ddc && (i===2 || (i===3 && current.volume==null)) ? '' : '<button data-action="tab-'+(i===4?7:i)+'" class="'+
        (Math.min(tab,4)===i?'sel':'')+'">'+icon(navIcons[i])+name+'</button>').join('')
    $('h1').textContent=tabs[tab]||more
    $('#status').textContent=message
    $('#page').innerHTML=(!identity && [4,5].includes(tab)?'<p>'+t('Profiles last until disconnect.','Профили хранятся до отключения.')+'</p>':'')+pages[tab]()
    footer()
    draw(live())
    main.scrollTop=scroll
    document.querySelectorAll('button,input,select').forEach(el=>el.disabled=busy)
}
function available(id,values) {
    return id in current || (id==='pbp-layout' && values.pip===2 && 'pip' in current)
}
function stage(values) {
    draft = {}
    for (const id in values) if (available(id,values) && values[id]!==current[id]) draft[id]=values[id]
}
function apply() {
    const v = live()
    if (v.motion && ('brightness' in draft || 'response' in draft || draft.hdcr || draft['adaptive-sync'] || draft.pip || draft['ai-vision'])) {
        message = t('Disable MPRT or conflicting controls first.','Сначала отключите MPRT или конфликтующие настройки.')
        render()
        return
    }
    if (('input' in draft || 'kvm' in draft) && !confirm(t('Switching may disconnect video or USB. Continue?','Переключение может отключить изображение или USB. Продолжить?'))) return
    if (draft.motion && (current.hdcr || current['adaptive-sync'] || current.pip || current['ai-vision'])) {
        message=t('Turn off HDCR, Sync, PIP and AI Vision before MPRT.','Перед включением MPRT отключите HDCR, Sync, PIP и AI Vision.')
        return render()
    }
    transfer(draft)
}
document.oninput = e => {
    const el = e.target, id = el.dataset.id
    if (el.id==='split') {
        split=Number(el.value)
        el.parentElement.style.setProperty('--split',split+'%')
        return
    }
    if (!id || busy) return
    const n = el.type==='checkbox'?Number(el.checked):Number(el.value)
    if (n===current[id]) delete draft[id]
    else draft[id]=n
    active = ''
    if (el.type==='range') {
        el.style.setProperty('--progress',100*n/el.max+'%')
        el.closest('.control').querySelector('output').textContent = label(features[id],n)
        footer()
        draw(live())
    } else if (instant && Object.keys(draft).length===1) apply()
    else render()
}
document.onchange = e => {
    if (e.target.type==='range' && instant && !busy && Object.keys(draft).length===1) apply()
}
function saveProfile() {
    if (!Object.keys(current).length) {
        message=t('Refresh the display first.','Сначала обновите данные монитора.')
        return
    }
    const name = (prompt(t('Profile name','Имя профиля'),active)||'').trim()
    if (!name) return
    const existing = profiles.find(p=>p.name===name)
    if (existing && !confirm(t('Replace profile?','Заменить профиль?'))) return
    const values = live()
    if (('input' in values || 'kvm' in values) && !confirm(t('Include input and KVM in this profile?','Включить вход и KVM в профиль?'))) {
        delete values.input
        delete values.kvm
    }
    if (values.motion) {
        delete values.brightness
        delete values.response
    }
    if (existing) existing.values = values
    else profiles.push({name,values})
    active = name
    persist()
}
document.onclick = e => {
    const el = e.target.closest('button')
    if (!el || busy) return
    if (el.dataset.key) {
        const key=el.dataset.key
        const value=Number(el.dataset.value)
        if (value===current[key]) delete draft[key]
        else draft[key]=value
        if (key==='pip' && value!==2) delete draft['pbp-layout']
        active=''
        render()
        if (instant && Object.keys(draft).length===1) apply()
        return
    }
    if (el.id==='device' && !choosing && tab>=4 && tab<=6) {
        tab=7
        $('main').scrollTop=0
        return render()
    }
    if (el.id==='device' || el.dataset.action==='devices') {
        if (Object.keys(draft).length && !confirm(t('Discard edits?','Отменить изменения?'))) return
        draft = {}
        Android.select('')
        return deviceList()
    }
    const [action,index] = el.dataset.action.split('-')
    const i = Number(index)
    const p = profiles[i]
    switch(action) {
        case 'demo': return selectDisplay('','')
        case 'usb': Android.select(devices[i][0]); return
        case 'tab': tab=i; $('main').scrollTop=0; break
        case 'apply': return apply()
        case 'pause':
            paused=!paused
            $('.plane').classList.toggle('paused',paused)
            el.textContent=paused?t('▶ Play','▶ Пуск'):t('Ⅱ Pause','Ⅱ Пауза')
            return
        case 'refresh':
            if (Object.keys(draft).length && !confirm(t('Discard edits?','Отменить изменения?'))) return
            draft={}
            active=''
            return transfer({})
        case 'discard': draft={}; active=''; message=''; break
        case 'save': saveProfile(); break
        case 'template':
        case 'load': {
            if (Object.keys(draft).length && !confirm(t('Replace pending edits?','Заменить текущие изменения?'))) return
            const item = action==='load'?p:templates[i]
            stage(item.values)
            active=item.name
            if (Object.keys(item.values).some(key=>!available(key,item.values))) {
                message=t('Some profile settings are unavailable.','Часть настроек профиля недоступна.')
            }
            tab=0
            $('main').scrollTop=0
            break
        }
        case 'rename': {
            const name = (prompt(t('Profile name','Имя профиля'),p.name)||'').trim()
            if (!name || profiles.some(item=>item.name===name)) return
            rules.forEach(r=>{if (r.name===p.name) r.name=name})
            if (active===p.name) active=name
            p.name=name
            break
        }
        case 'delete':
            if (!confirm(t('Delete profile and rules?','Удалить профиль и правила?'))) return
            rules=rules.filter(r=>r.name!==p.name)
            if (active===p.name) active=''
            profiles.splice(i,1)
            break
        case 'instant':
            if (instant || !path || confirm(t('Send individual edits to the monitor immediately?','Сразу отправлять изменения на монитор?'))) instant=!instant
            break
        case 'toggle': automatic=!automatic; break
        case 'add': {
            const time=$('#time').value
            if (!time) return
            rules=rules.filter(r=>r.time!==time)
            rules.push({time,name:profiles[$('#profile').value].name})
            rules.sort((a,b)=>a.time.localeCompare(b.time))
            break
        }
        case 'remove': rules.splice(i,1); break
    }
    persist()
    render()
}
setInterval(()=>{
    const now=new Date()
    const time=now.toTimeString().slice(0,5)
    const minute=now.toDateString()+time
    if (minute===lastMinute) return
    lastMinute=minute
    if (!automatic || document.hidden || choosing || busy || Object.keys(draft).length) return
    const rule=rules.find(r=>r.time===time)
    if (!rule) return
    const p=profiles.find(item=>item.name===rule.name)
    if (!p) return
    stage(p.values)
    delete draft.input
    delete draft.kvm
    if (Object.keys(draft).length) {
        active=p.name
        record('◷ '+p.name)
        apply()
    }
},1000)
deviceList()
