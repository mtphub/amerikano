"""Uygulamayı iPhone ve iPad simülatöründe açıp App Store boyutunda ekran görüntüsü alır. Codemagic çalıştırır."""
import json, pathlib, re, subprocess, sys, time

kimlik, uygulama = sys.argv[1:3]
OLCU = {  # App Store Connect'in kabul ettiği dikey boyutlar
    'iphone': {(1179, 2556), (1206, 2622)},
    'ipad': {(2064, 2752), (2048, 2732)},
}
ADAY = {
    'iphone': [r'^iPhone \d+ Pro$', r'^iPhone 1[5-9]$'],
    'ipad': [r'^iPad Pro 13-inch', r'^iPad Air 13-inch'],
}

def sim(*a, **k):
    return subprocess.run(['xcrun', 'simctl', *a], check=True, text=True, capture_output=True, timeout=600, **k).stdout.strip()

def boyut(p):
    o = subprocess.run(['sips', '-g', 'pixelWidth', '-g', 'pixelHeight', str(p)], check=True, text=True, capture_output=True).stdout
    return tuple(int(x) for x in re.findall(r'pixel(?:Width|Height): (\d+)', o))

surum = [r for r in json.loads(sim('list', 'runtimes', '-j'))['runtimes'] if r['isAvailable'] and r['identifier'].split('.')[-1].startswith('iOS')][-1]
turler = surum.get('supportedDeviceTypes') or json.loads(sim('list', 'devicetypes', '-j'))['devicetypes']
klasor = pathlib.Path('ekranlar'); klasor.mkdir(exist_ok=True)
print('Sürüm:', surum['name'])

for tur, desenler in ADAY.items():
    adaylar = [t for d in desenler for t in reversed(turler) if re.search(d, t['name'])]
    assert adaylar, f'{tur} simülatörü yok: ' + ', '.join(t['name'] for t in turler)
    tamam = False
    for t in adaylar:
        cihaz = sim('create', f'Amerikano {tur}', t['identifier'], surum['identifier'])
        try:
            sim('boot', cihaz); sim('bootstatus', cihaz, '-b')
            deneme = klasor / 'deneme.jpg'
            sim('io', cihaz, 'screenshot', '--type=jpeg', str(deneme))
            b = boyut(deneme); deneme.unlink()
            print(t['name'], b)
            if b not in OLCU[tur]:
                continue
            try:
                sim('status_bar', cihaz, 'override', '--time', '9:41', '--batteryState', 'charged', '--batteryLevel', '100', '--wifiBars', '3', '--cellularBars', '4')
            except subprocess.CalledProcessError as e:
                print('Durum çubuğu ayarlanamadı:', e.stderr)
            sim('install', cihaz, uygulama)
            for i, ekran in enumerate(['yeni', 'tablo', 'kazanan', 'gecmis', 'tema'], 1):
                arg = [] if ekran == 'yeni' else ['-ornek', ekran]
                sim('launch', '--terminate-running-process', cihaz, kimlik, *arg)
                time.sleep(10 if i == 1 else 6)
                sim('io', cihaz, 'screenshot', '--type=jpeg', str(klasor / f'{tur}-{i}-{ekran}.jpg'))
            # Uygulama çöktüyse burada anlaşılır
            assert kimlik in sim('spawn', cihaz, 'launchctl', 'list'), 'Uygulama açık kalmadı'
            tamam = True
            break
        finally:
            subprocess.run(['xcrun', 'simctl', 'delete', cihaz])
    assert tamam, f'{tur} için uygun boyutta simülatör bulunamadı'
print('tamam')
