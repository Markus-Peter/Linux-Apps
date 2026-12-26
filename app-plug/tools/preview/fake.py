# Example data for the previews (not measured) – what `app-plug status --json` will return.
import json, time
NAMES={'en':{'ai':'Local AI','web':'Web browsers','office':'Office','mail':'Mail and chat','system':'System','games':'Games','devices':'Devices',
             'bt':'Bluetooth','bt_on':'On · 2 devices connected','phone':'Phone','phone_n':'Connected over Bluetooth · KDE Connect',
             'head':'Headphones with microphone','head_n':'Connected over Bluetooth','mic':'Microphone (built in)','mic_n':'Listening · used by Signal',
             'usbmic':'USB microphone','usbmic_n':'Plugged in · muted','tries':'Tried 4 times, blocked','local':'Local network only'},
       'de':{'ai':'Lokale KI','web':'Webbrowser','office':'Büro','mail':'Mail und Chat','system':'System','games':'Spiele','devices':'Geräte',
             'bt':'Bluetooth','bt_on':'An · 2 Geräte verbunden','phone':'Handy','phone_n':'Über Bluetooth verbunden · KDE Connect',
             'head':'Kopfhörer mit Mikrofon','head_n':'Über Bluetooth verbunden','mic':'Mikrofon (eingebaut)','mic_n':'Hört zu · genutzt von Signal',
             'usbmic':'USB-Mikrofon','usbmic_n':'Eingesteckt · stumm','tries':'4 Versuche, blockiert','local':'Nur lokales Netz'}}
def status(lang='en'):
    n=NAMES.get(lang, NAMES["en"])
    A=lambda i,name,icon,on,up=0,down=0,note=None:{'id':i,'name':name,'icon':icon,'on':on,'up':up,'down':down,'asks':False,'allowed':True,'blocked':0,'mode':'online' if on else 'paused',**(note or {})}
    return {'paused':False,'rate':{'up':84000,'down':1200000},
      'spark':[3,4,3,6,9,7,5,4,8,14,11,9,7,6,9,12,18,15,10,8,6,7,9,8],
      'waiting':[{'id':'obsidian','name':'Obsidian','icon':'md.obsidian.Obsidian','host':'sync.obsidian.md','port':443,'category':'office'}],
      'categories':[
        {'id':'ai','name':n['ai'],'glyph':'ai','apps':[A('ollama','Ollama','ollama',True,1.2e6,38e6),A('lmstudio','LM Studio','lm-studio',False),A('openwebui','Open WebUI','open-webui',True,14e3,220e3)]},
        {'id':'web','name':n['web'],'glyph':'web','apps':[A('firefox','Firefox','org.mozilla.firefox',True,96e6,2.1e9),A('chromium','Chromium','chromium',True,3e6,41e6)]},
        {'id':'office','name':n['office'],'glyph':'office','apps':[A('libreoffice','LibreOffice','libreoffice-startcenter',False,note={'blocked':4}),A('onlyoffice','OnlyOffice','onlyoffice',False)]},
        {'id':'mail','name':n['mail'],'glyph':'mail','apps':[A('thunderbird','Thunderbird','thunderbird',True,22e6,180e6),A('signal','Signal','signal',True,6e6,30e6)]},
        {'id':'system','name':n['system'],'glyph':'system','apps':[A('discover','Discover','plasmadiscover',True,2e6,1.4e9),A('kdeconnect','KDE Connect','kdeconnect',True,note={'mode':'lan'})]},
        {'id':'games','name':n['games'],'glyph':'games','apps':[A('steam','Steam','steam',True,4e6,12e9)]},
        {'id':'devices','name':n['devices'],'glyph':'devices','devices':True,'items':[
            {'id':'bluetooth','n':2,'name':n['bt'],'icon':'bluetooth','on':True,'note':'on'},
            {'id':'bt-phone','name':n['phone'],'icon':'phone','on':True,'note':'connected'},
            {'id':'bt-headset','name':n['head'],'icon':'headset','on':True,'note':'connected'},
            {'id':'mic-builtin','name':n['mic'],'icon':'microphone','on':True,'note':'listening'},
            {'id':'mic-usb','name':n['usbmic'],'icon':'usb-microphone','on':False,'note':'quiet'}]}]}
def run(cmd,lang):
    if 'status --json' in cmd: return json.dumps(status(lang))
    if 'avola-partner json' in cmd: return json.dumps({'partners':[{'key':'theme','colour':'#5AA8E6'}]})
    return ''

def window_status(lang='en', roundness=100):
    """the same shape as `app-plug status --json --app ollama`"""
    s = status(lang)
    now = time.time(); mid = now - now % 86400
    for c in s['categories']:
        for a in c.get('apps', []): a.update(conns=14 if a['on'] else 0, running=True, once=False, lan=0, rate=[0, 0], iconPath='')
    H = lambda v: [x * 1e6 for x in v]
    for w in s['waiting']: w['row'] = w['id']
    P = lambda host, ip, port, up, down, conns, ago, ips=1, b=0: dict(host=host, ip=ip, ips=ips, port=port, up=up, down=down, conns=conns, last=now - ago, blocked=b)
    s.update({'engine': 'plug', 'look': {'roundness': roundness}, 'negative': '#da4453',
      'totals': {'up': 312e6, 'down': 4.1e9, 'blocked': 37},
      'hourly': {'series': [
         {'id': 'firefox', 'name': 'Firefox', 'values': H([1,0,0,0,0,0,1,3,6,9,8,7,5,6,8,9,11,10,7,4,2,1,0,0])},
         {'id': 'thunderbird', 'name': 'Thunderbird', 'values': H([0,0,0,0,0,0,0,2,4,1,1,2,1,1,3,1,1,2,1,0,0,0,0,0])},
         {'id': 'ollama', 'name': 'Ollama', 'values': H([0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0])},
         {'id': 'other', 'name': 'Other', 'values': H([0,0,0,0,0,1,1,1,2,2,1,1,2,1,2,2,2,1,1,1,1,0,0,0])}]},
      'feed': [{'time': t, 'app': a, 'id': a.lower(), 'host': h, 'port': 443, 'result': r} for t, a, h, r in (
               ('13:41', 'Ollama', 'registry.ollama.ai', 'allowed'), ('12:18', 'LibreOffice', 'update.libreoffice.org', 'blocked'),
               ('11:02', 'Discover', 'dl.flathub.org', 'allowed'), ('09:47', 'Signal', 'chat.signal.org', 'allowed'))],
      'detail': {'days': [[mid - (6 - i) * 86400, v * 1e6] for i, v in enumerate([.4, .1, 3.8, .2, .3, .6, 1.2])], 'units': ['ollama.service'],
         'places': [P('registry.ollama.ai', '203.0.113.24', 443, .9e6, 37.6e6, 9, 900, 3), P('github.com', '198.51.100.7', 443, .3e6, .4e6, 3, 90000),
                    P('ollama.com', '192.0.2.10', 443, 0, 0, 2, 20000, b=1)]}})
    B = lambda host, ip, port, conns, ago: dict(host=host, ip=ip, port=port, conns=conns, last=now - ago)
    s['waiting'] = [{'id': 'app.zen_browser.zen', 'row': 'app.zen_browser.zen', 'name': 'Zen Browser', 'icon': 'zen', 'host': 'updates.zen-browser.app', 'port': 443, 'category': 'web'}]
    s['tried'] = [
        {'id': 'app.zen_browser.zen', 'name': 'Zen Browser', 'icon': 'zen', 'iconPath': '', 'state': 'new', 'blocked': 25, 'places': [
            B('updates.zen-browser.app', '203.0.113.40', 443, 11, 60), B('firefox.settings.services.mozilla.com', '198.51.100.21', 443, 9, 75), B('192.0.2.77', '192.0.2.77', 443, 5, 80)]},
        {'id': 'libreoffice', 'name': 'LibreOffice', 'icon': 'libreoffice-startcenter', 'iconPath': '', 'state': 'paused', 'blocked': 8, 'places': [B('update.libreoffice.org', '203.0.113.9', 443, 8, 5400)]},
        {'id': 'kdeconnect', 'name': 'KDE Connect', 'icon': 'kdeconnect', 'iconPath': '', 'state': 'lan', 'blocked': 4, 'places': [B('198.51.100.60', '198.51.100.60', 1716, 4, 9000)]}]
    return s
