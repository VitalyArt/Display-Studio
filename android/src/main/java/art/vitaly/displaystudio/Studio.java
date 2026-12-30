package art.vitaly.displaystudio;

import android.app.*;
import android.content.*;
import android.hardware.usb.*;
import android.os.*;
import android.webkit.*;
import org.json.*;
import java.io.*;
import java.util.concurrent.*;

public final class Studio extends Activity {
    private static final String PERMISSION = "art.vitaly.displaystudio.USB_PERMISSION";
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private UsbManager manager;
    private WebView web;
    private JSONArray schema;
    private UsbDevice pending, selected;
    // Accessed only by the serial USB worker. Never bind a profile to an adapter serial.
    private byte[] panelEdid;

    private String asset(String name) throws IOException {
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(getAssets().open(name)))) {
            StringBuilder text = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) text.append(line).append('\n');
            return text.toString();
        }
    }

    private String sceneUri() throws IOException {
        try (InputStream input = getAssets().open("scene.jpg");
             ByteArrayOutputStream bytes = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) != -1) bytes.write(buffer, 0, count);
            return "data:image/jpeg;base64," + android.util.Base64.encodeToString(
                bytes.toByteArray(), android.util.Base64.NO_WRAP);
        }
    }

    private void event(String name, Object data) {
        runOnUiThread(() -> {
            if (!isDestroyed()) web.evaluateJavascript("receive('" + name + "'," + JSONObject.wrap(data) + ")", null);
        });
    }

    private final BroadcastReceiver receiver = new BroadcastReceiver() {
        public void onReceive(Context context, Intent intent) {
            if (PERMISSION.equals(intent.getAction()) && pending != null) {
                UsbDevice device = pending;
                pending = null;
                if (manager.hasPermission(device)) connect(device);
                else event("denied", false);
            } else if (UsbManager.ACTION_USB_DEVICE_DETACHED.equals(intent.getAction())) {
                UsbDevice device = intent.getParcelableExtra(UsbManager.EXTRA_DEVICE);
                if (device != null && (device.equals(selected) || device.equals(pending))) {
                    pending = selected = null;
                    event("detached", false);
                }
            }
        }
    };

    private void connect(UsbDevice device) {
        selected = device;
        if (TinyUsb.matches(device)) {
            worker.execute(() -> panelEdid = null);
            event("connected", new JSONArray().put(device.getDeviceName()).put("")
                .put("DDC/CI").put("").put(true));
            return;
        }
        String serial = null;
        try { serial = device.getSerialNumber(); } catch (SecurityException ignored) {}
        JSONArray info = new JSONArray();
        info.put(device.getDeviceName());
        info.put(serial == null || serial.matches("0*") ? "" : serial);
        String name = device.getProductName();
        double ratio = 16.0 / 9;
        android.hardware.display.DisplayManager displays = getSystemService(android.hardware.display.DisplayManager.class);
        android.view.Display[] panels = displays.getDisplays(android.hardware.display.DisplayManager.DISPLAY_CATEGORY_PRESENTATION);
        if (panels.length == 1) {
            android.view.Display panel = panels[0];
            String title = panel.getName();
            if (title.equalsIgnoreCase(name) || title.toUpperCase(java.util.Locale.ROOT).matches(".*(MSI|MAG ?401QR).*")) {
                android.graphics.Point size = new android.graphics.Point();
                panel.getRealSize(size);
                if (size.x > 0 && size.y > 0) ratio = (double) size.x / size.y;
                name = title;
            }
        }
        info.put(name == null ? "" : name);
        info.put(String.valueOf(ratio));
        event("connected", info);
    }

    private static boolean compatible(UsbDevice d) {
        return d != null && (TinyUsb.matches(d) || (d.getVendorId() == 0x1462 && d.getProductId() == 0x3fa4));
    }

    public final class Bridge {
        @JavascriptInterface public String scan() {
            JSONArray devices = new JSONArray();
            if (manager != null) for (UsbDevice d : manager.getDeviceList().values()) {
                if (compatible(d)) devices.put(new JSONArray().put(d.getDeviceName())
                    .put(TinyUsb.matches(d) ? "DDC/CI · I²C-Tiny-USB" : "MSI · USB HID"));
            }
            return devices.toString();
        }

        @JavascriptInterface public void select(String path) {
            runOnUiThread(() -> {
                selected = pending = null;
                if (path.isEmpty()) return;
                UsbDevice device = manager.getDeviceList().get(path);
                if (!compatible(device)) {
                    event("detached", false);
                    return;
                }
                if (manager.hasPermission(device)) connect(device);
                else {
                    pending = device;
                    Intent reply = new Intent(PERMISSION).setPackage(getPackageName());
                    manager.requestPermission(device, PendingIntent.getBroadcast(Studio.this, 0,
                        reply, PendingIntent.FLAG_IMMUTABLE));
                }
            });
        }

        @JavascriptInterface public void transfer(int ticket, String changes) {
            runOnUiThread(() -> {
                UsbDevice target = selected;
                worker.execute(() -> execute(target, ticket, changes));
            });
        }
    }

    private void execute(UsbDevice device, int ticket, String changes) {
        JSONObject values = new JSONObject();
        JSONObject errors = new JSONObject();
        JSONArray panel = new JSONArray();
        try {
            JSONObject request = new JSONObject(changes);
            if (device == null || !manager.hasPermission(device)) throw new IOException("USB disconnected");
            if (TinyUsb.matches(device)) {
                try (TinyUsb usb = new TinyUsb(manager, device)) {
                    Ddc ddc = new Ddc(usb);
                    if (panelEdid == null && request.length() == 0) panelEdid = ddc.edid;
                    if (!java.util.Arrays.equals(panelEdid, ddc.edid))
                        throw new IOException("Display changed. Select the adapter again.");
                    panel.put(ddc.name()).put(String.valueOf(ddc.ratio()));
                    for (java.util.Iterator<String> keys = request.keys(); keys.hasNext();) {
                        String id = keys.next();
                        if (Ddc.code(id) < 0 || request.getInt(id) < 0 || request.getInt(id) > 100)
                            throw new IOException("Invalid DDC setting");
                    }
                    for (int i = 0; i < schema.length(); i++) {
                        String id = schema.getJSONObject(i).getString("id");
                        if (Ddc.code(id) < 0 || (request.length() > 0 && !request.has(id))) continue;
                        try {
                            values.put(id, ddc.access(id, request.has(id) ? request.getInt(id) : null));
                        } catch (IOException e) {
                            errors.put(id, e.getMessage());
                            if (request.length() > 0) break;
                        }
                    }
                }
            } else try (Monitor monitor = Monitor.open(manager, device)) {
                for (int i = 0; i < schema.length(); i++) {
                    JSONObject feature = schema.getJSONObject(i);
                    String id = feature.getString("id");
                    String code = feature.getString("code");
                    int max = feature.getInt("max");
                    if (id.equals("pbp-layout") && !request.has(id)) {
                        if (values.optInt("pip", -1) != 2) continue;
                    } else if (request.length() > 0 && !request.has(id)) continue;
                    try {
                        int value;
                        if (request.has(id)) {
                            int wanted = request.getInt(id);
                            if (wanted < 0 || wanted > max) throw new IOException("Invalid value");
                            value = monitor.apply(code, wanted, max);
                        } else value = monitor.read(code, max);
                        values.put(id, value);
                    } catch (IOException e) {
                        errors.put(id, e.getMessage());
                        if (request.length() > 0) break;
                    }
                }
            }
        } catch (Exception e) {
            errors = new JSONObject(java.util.Collections.singletonMap("USB", e.toString()));
        }
        event("result", new JSONArray().put(ticket).put(values).put(errors).put(panel));
    }

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        manager = getSystemService(UsbManager.class);
        IntentFilter filter = new IntentFilter(PERMISSION);
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver, filter, RECEIVER_NOT_EXPORTED);
        else registerLegacyReceiver(filter);
        registerReceiver(receiver, new IntentFilter(UsbManager.ACTION_USB_DEVICE_DETACHED));
        web = new WebView(this);
        setContentView(web);
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                return true;
            }
        });
        web.setWebChromeClient(new WebChromeClient());
        WebSettings settings = web.getSettings();
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setBlockNetworkLoads(true);
        settings.setDomStorageEnabled(true);
        settings.setJavaScriptEnabled(true);
        web.addJavascriptInterface(new Bridge(), "Android");
        try {
            schema = new JSONArray(asset("settings.json"));
            String page = asset("index.html").replace("/*STYLE*/", asset("studio.css"))
                .replace("scene.jpg", sceneUri())
                .replace("/*SCHEMA*/", schema.toString()).replace("/*APP*/", asset("studio.js"));
            web.loadDataWithBaseURL("https://studio.invalid/", page, "text/html", "UTF-8", null);
        } catch (Exception e) { throw new IllegalStateException(e); }
    }

    @android.annotation.SuppressLint("UnspecifiedRegisterReceiverFlag")
    private void registerLegacyReceiver(IntentFilter filter) {
        registerReceiver(receiver, filter, "art.vitaly.displaystudio.permission.USB_RESULT", null);
    }

    @Override protected void onDestroy() {
        unregisterReceiver(receiver);
        worker.shutdown();
        web.destroy();
        super.onDestroy();
    }
}
