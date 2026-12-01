import 'dart:async';
import 'dart:js_interop';

@JS('eval')
external JSPromise<JSString?> _evalCapture(JSString code);

/// Opens a lightweight HTML5 laptop webcam preview overlay via
/// `navigator.mediaDevices.getUserMedia` (falling back to a file/camera input
/// if webcam permission is unavailable) and returns a compressed JPEG data URL.
Future<String?> captureCameraPhotoDataUrl() async {
  const script = r'''
(async () => {
  const pickFileFallback = () => new Promise((resolve) => {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = 'image/*';
    input.capture = 'environment';
    input.onchange = () => {
      const file = input.files && input.files[0];
      if (!file) return resolve(null);
      const reader = new FileReader();
      reader.onload = () => resolve(typeof reader.result === 'string' ? reader.result : null);
      reader.onerror = () => resolve(null);
      reader.readAsDataURL(file);
    };
    input.oncancel = () => resolve(null);
    input.click();
  });

  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    return await pickFileFallback();
  }

  let stream;
  try {
    stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' }, audio: false });
  } catch (_) {
    return await pickFileFallback();
  }

  return await new Promise((resolve) => {
    const overlay = document.createElement('div');
    overlay.style.cssText = 'position:fixed;inset:0;z-index:999999;background:rgba(11,12,10,0.88);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:20px;font-family:system-ui,sans-serif;';

    const title = document.createElement('div');
    title.textContent = 'Odyssey Map Gallery — Laptop Camera';
    title.style.cssText = 'color:#F2F7EC;font-size:18px;font-weight:600;';

    const video = document.createElement('video');
    video.autoplay = true;
    video.playsInline = true;
    video.srcObject = stream;
    video.style.cssText = 'max-width:min(640px,92vw);max-height:60vh;border-radius:20px;border:2px solid #C6F432;background:#151712;';

    const row = document.createElement('div');
    row.style.cssText = 'display:flex;gap:12px;flex-wrap:wrap;justify-content:center;';

    const cleanup = () => {
      stream.getTracks().forEach((t) => t.stop());
      overlay.remove();
    };

    const snapBtn = document.createElement('button');
    snapBtn.textContent = 'Capture Photo';
    snapBtn.style.cssText = 'background:#C6F432;color:#0E0F0C;border:none;border-radius:999px;padding:12px 24px;font-size:15px;font-weight:700;cursor:pointer;';
    snapBtn.onclick = () => {
      const vw = video.videoWidth || 640;
      const vh = video.videoHeight || 480;
      const scale = Math.min(1, 720 / Math.max(vw, vh));
      const canvas = document.createElement('canvas');
      canvas.width = Math.round(vw * scale);
      canvas.height = Math.round(vh * scale);
      canvas.getContext('2d').drawImage(video, 0, 0, canvas.width, canvas.height);
      const dataUrl = canvas.toDataURL('image/jpeg', 0.82);
      cleanup();
      resolve(dataUrl);
    };

    const fileBtn = document.createElement('button');
    fileBtn.textContent = 'Upload File Instead';
    fileBtn.style.cssText = 'background:#1E2119;color:#F2F7EC;border:1px solid #4E5647;border-radius:999px;padding:12px 20px;font-size:14px;font-weight:600;cursor:pointer;';
    fileBtn.onclick = async () => {
      cleanup();
      resolve(await pickFileFallback());
    };

    const cancelBtn = document.createElement('button');
    cancelBtn.textContent = 'Cancel';
    cancelBtn.style.cssText = 'background:transparent;color:#A3AA9C;border:1px solid #4E5647;border-radius:999px;padding:12px 20px;font-size:14px;cursor:pointer;';
    cancelBtn.onclick = () => {
      cleanup();
      resolve(null);
    };

    row.append(snapBtn, fileBtn, cancelBtn);
    overlay.append(title, video, row);
    document.body.appendChild(overlay);
  });
})()
''';
  try {
    final result = await _evalCapture(script.toJS).toDart;
    return result?.toDart;
  } on Object {
    return null;
  }
}
