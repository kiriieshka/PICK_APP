from pathlib import Path
import plistlib,re
root=Path(__file__).resolve().parents[1]
p=root/'ios/Runner/Info.plist'
with p.open('rb') as f: info=plistlib.load(f)
info['NSCameraUsageDescription']='PICK uses the camera to show your training area during workouts.'
info['NSMicrophoneUsageDescription']='Reserved for camera plugin compatibility; PICK does not record audio in this build.'
info['CFBundleDisplayName']='PICK'
with p.open('wb') as f: plistlib.dump(info,f)
manifest=root/'android/app/src/main/AndroidManifest.xml'
s=manifest.read_text()
if 'android.permission.CAMERA' not in s:s=s.replace('<application','<uses-permission android:name="android.permission.CAMERA" />\n    <uses-feature android:name="android.hardware.camera" android:required="false" />\n    <application',1)
if 'android.intent.action.TTS_SERVICE' not in s:
    if '<queries>' in s:s=s.replace('<queries>','<queries>\n        <intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>',1)
    else:s=s.replace('</manifest>','<queries><intent><action android:name="android.intent.action.TTS_SERVICE" /></intent></queries></manifest>')
s=re.sub(r'android:label="[^"]*"','android:label="PICK"',s,count=1);manifest.write_text(s)
for p in (root/'android/app').glob('build.gradle*'):
    s=p.read_text();s=re.sub(r'minSdk(?:Version)?\s*=\s*flutter\.minSdkVersion','minSdk = 24',s);s=re.sub(r'minSdkVersion\s+flutter\.minSdkVersion','minSdkVersion 24',s);p.write_text(s)
p=root/'ios/Runner.xcodeproj/project.pbxproj'
s=p.read_text();s=re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = (\d+)(?:\.\d+)?;',lambda m:'IPHONEOS_DEPLOYMENT_TARGET = 13.0;' if int(m[1])<13 else m[0],s);p.write_text(s)
p=root/'ios/Podfile'
if p.exists():
    s=p.read_text();s=re.sub(r"(?m)^\s*#?\s*platform :ios, '[^']+'", "platform :ios, '13.0'",s,count=1);p.write_text(s)
