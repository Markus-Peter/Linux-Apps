# Example data for the previews (not measured) – what `app-plug status --json` will return.
import json
NAMES={'en':{'ai':'Local AI','web':'Web browsers','office':'Office','mail':'Mail and chat','system':'System','games':'Games','devices':'Devices',
             'bt':'Bluetooth','bt_on':'On · 2 devices connected','phone':'Phone','phone_n':'Connected over Bluetooth · KDE Connect',
             'head':'Headphones with microphone','head_n':'Connected over Bluetooth','mic':'Microphone (built in)','mic_n':'Listening · used by Signal',
             'usbmic':'USB microphone','usbmic_n':'Plugged in · muted','tries':'Tried 4 times, blocked','local':'Local network only'},
       'de':{'ai':'Lokale KI','web':'Webbrowser','office':'Büro','mail':'Mail und Chat','system':'System','games':'Spiele','devices':'Geräte',
             'bt':'Bluetooth','bt_on':'An · 2 Geräte verbunden','phone':'Handy','phone_n':'Über Bluetooth verbunden · KDE Connect',
             'head':'Kopfhörer mit Mikrofon','head_n':'Über Bluetooth verbunden','mic':'Mikrofon (eingebaut)','mic_n':'Hört zu · genutzt von Signal',
             'usbmic':'USB-Mikrofon','usbmic_n':'Eingesteckt · stumm','tries':'4 Versuche, blockiert','local':'Nur lokales Netz'}}
def status(lang='en'):
    n=NAMES[lang]
    A=lambda i,name,icon,on,up=0,down=0,note=None:{'id':i,'name':name,'icon':icon,'on':on,'up':up,'down':down,**({'note':note} if note else {})}
    return {'paused':False,'rate':{'up':84000,'down':1200000},
      'spark':[3,4,3,6,9,7,5,4,8,14,11,9,7,6,9,12,18,15,10,8,6,7,9,8],
      'waiting':[{'id':'obsidian','name':'Obsidian','icon':'md.obsidian.Obsidian','host':'sync.obsidian.md','port':443,'category':'office'}],
      'categories':[
        {'id':'ai','name':n['ai'],'glyph':'ai','apps':[A('ollama','Ollama','ollama',True,1.2e6,38e6),A('lmstudio','LM Studio','lm-studio',False),A('openwebui','Open WebUI','open-webui',True,14e3,220e3)]},
        {'id':'web','name':n['web'],'glyph':'web','apps':[A('firefox','Firefox','org.mozilla.firefox',True,96e6,2.1e9),A('chromium','Chromium','chromium',True,3e6,41e6)]},
        {'id':'office','name':n['office'],'glyph':'office','apps':[A('libreoffice','LibreOffice','libreoffice-startcenter',False,note=n['tries']),A('onlyoffice','OnlyOffice','onlyoffice',False)]},
        {'id':'mail','name':n['mail'],'glyph':'mail','apps':[A('thunderbird','Thunderbird','thunderbird',True,22e6,180e6),A('signal','Signal','signal',True,6e6,30e6)]},
        {'id':'system','name':n['system'],'glyph':'system','apps':[A('discover','Discover','plasmadiscover',True,2e6,1.4e9),A('kdeconnect','KDE Connect','kdeconnect',True,note=n['local'])]},
        {'id':'games','name':n['games'],'glyph':'games','apps':[A('steam','Steam','steam',True,4e6,12e9)]},
        {'id':'devices','name':n['devices'],'glyph':'devices','devices':True,'items':[
            {'id':'bluetooth','name':n['bt'],'icon':'bluetooth','on':True,'note':n['bt_on']},
            {'id':'bt-phone','name':n['phone'],'icon':'phone','on':True,'note':n['phone_n']},
            {'id':'bt-headset','name':n['head'],'icon':'headset','on':True,'note':n['head_n']},
            {'id':'mic-builtin','name':n['mic'],'icon':'microphone','on':True,'note':n['mic_n']},
            {'id':'mic-usb','name':n['usbmic'],'icon':'usb-microphone','on':False,'note':n['usbmic_n']}]}]}
def run(cmd,lang):
    if 'status --json' in cmd: return json.dumps(status(lang))
    if 'avola-partner json' in cmd: return json.dumps({'partners':[{'key':'theme','colour':'#5AA8E6'}]})
    return ''

def window_status(lang='en', roundness=100):
    s = status(lang)
    de = lang == 'de'
    s.update({'engine': 'plug', 'look': {'roundness': roundness},
      'totals': {'up': 312e6, 'down': 4.1e9, 'blocked': 37},
      'hourly': {'series': [
         {'name': 'Firefox', 'values': [x*1e6 for x in [1,0,0,0,0,0,1,3,6,9,8,7,5,6,8,9,11,10,7,4,2,1,0,0]]},
         {'name': 'Thunderbird', 'values': [x*1e6 for x in [0,0,0,0,0,0,0,2,4,1,1,2,1,1,3,1,1,2,1,0,0,0,0,0]]},
         {'name': 'Ollama', 'values': [x*1e6 for x in [0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0]]},
         {'name': 'Andere' if de else 'Other', 'values': [x*1e6 for x in [0,0,0,0,0,1,1,1,2,2,1,1,2,1,2,2,2,1,1,1,1,0,0,0]]}]},
      'feed': [{'time': '13:52', 'app': 'Obsidian', 'host': 'sync.obsidian.md', 'result': 'waiting'},
               {'time': '13:41', 'app': 'Ollama', 'host': 'registry.ollama.ai', 'result': 'allowed'},
               {'time': '12:18', 'app': 'LibreOffice', 'host': 'update.libreoffice.org', 'result': 'blocked'},
               {'time': '11:02', 'app': 'Discover', 'host': 'dl.flathub.org', 'result': 'allowed'},
               {'time': '09:47', 'app': 'Signal', 'host': 'chat.signal.org', 'result': 'allowed'}],
      'details': {'ollama': {'mode': 'online', 'connections': 14, 'blocked': 2,
         'where': '/usr/bin/ollama · ' + ('läuft als dein Benutzer · gestartet von ollama.service · zuerst gesehen 18. Dez.' if de else 'runs as your user · started by ollama.service · first seen 18 Dec'),
         'days': [{'day': d, 'up': v*1e6} for d, v in zip((['Do','Fr','Sa','So','Mo','Di','Heute'] if de else ['Thu','Fri','Sat','Sun','Mon','Tue','Today']), [0.4,0.1,3.8,0.2,0.3,0.6,1.2])],
         'places': [{'host': 'registry.ollama.ai', 'address': '203.0.113.24 · US', 'port': '443', 'up': 0.9e6, 'down': 37.6e6, 'count': '9', 'last': '13:41', 'rule': 'allow'},
                    {'host': 'github.com', 'address': '198.51.100.7 · US', 'port': '443', 'up': 0.3e6, 'down': 0.4e6, 'count': '3', 'last': '11:02', 'rule': 'allow'},
                    {'host': 'ollama.com', 'address': '192.0.2.10 · US', 'port': '443', 'up': 0, 'down': 0, 'count': '2 ' + ('Versuche' if de else 'tries'), 'last': '09:15', 'rule': 'block'},
                    {'host': 'dieser Computer' if de else 'this computer', 'address': '127.0.0.1', 'port': '11434', 'local': True, 'count': 'lokal' if de else 'local', 'last': 'jetzt' if de else 'now', 'rule': 'always'}]}}})
    return s
