package art.vitaly.displaystudio;

import android.hardware.usb.*;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;

final class Monitor implements AutoCloseable {
    final UsbDeviceConnection connection;
    final UsbInterface iface;
    final UsbEndpoint input, output;

    private Monitor(UsbDeviceConnection c, UsbInterface i, UsbEndpoint in, UsbEndpoint out) {
        connection = c;
        iface = i;
        input = in;
        output = out;
    }

    static Monitor open(UsbManager manager, UsbDevice device) throws IOException {
        for (int n = 0; n < device.getInterfaceCount(); n++) {
            UsbInterface i = device.getInterface(n);
            if (i.getInterfaceClass() != UsbConstants.USB_CLASS_HID || i.getInterfaceSubclass() != 0) continue;
            UsbEndpoint in = null, out = null;
            for (int j = 0; j < i.getEndpointCount(); j++) {
                UsbEndpoint ep = i.getEndpoint(j);
                if (ep.getType() != UsbConstants.USB_ENDPOINT_XFER_INT || ep.getMaxPacketSize() < 64) continue;
                if (ep.getDirection() == UsbConstants.USB_DIR_IN) in = ep;
                else out = ep;
            }
            if (in == null) continue;
            UsbDeviceConnection c = manager.openDevice(device);
            if (c == null) throw new IOException("Cannot open USB device");
            if (c.claimInterface(i, true)) return new Monitor(c, i, in, out);
            c.close();
        }
        throw new IOException("Monitor HID interface unavailable");
    }

    String exchange(String command) throws IOException {
        byte[] packet = new byte[64];
        packet[0] = 1;
        byte[] body = (command + "\r").getBytes(StandardCharsets.US_ASCII);
        System.arraycopy(body, 0, packet, 1, body.length);
        int sent = output == null
            ? connection.controlTransfer(0x21, 9, 0x0201, iface.getId(), packet, 64, 450)
            : connection.bulkTransfer(output, packet, 64, 450);
        if (sent != 64) throw new IOException("USB send failed");
        byte[] reply = new byte[64];
        int count = connection.bulkTransfer(input, reply, 64, 450);
        for (int i = 1; reply[0] == 1 && i < count; i++) {
            if (reply[i] == 13) return new String(reply, 1, i - 1, StandardCharsets.US_ASCII);
        }
        throw new IOException("Missing or incomplete monitor reply");
    }

    int read(String code, int max) throws IOException {
        String reply = exchange("58" + code);
        // V51 may temporarily return an incomplete layout during PBP activation.
        if (code.equals("006=0")) {
            for (int i = 0; i < 12 && reply.equals("5b006=000\0"); i++) {
                android.os.SystemClock.sleep(300);
                reply = exchange("58" + code);
            }
        }
        if (!reply.matches("5b" + code + "[0-9]{3}")) throw new IOException("Unexpected monitor reply");
        int value = Integer.parseInt(reply.substring(7));
        if (code.equals("00600") && value == 3) return 2;
        if (value > max) throw new IOException("Value outside supported range");
        return value;
    }

    int apply(String code, int value, int max) throws IOException {
        if (value < 0 || value > max) throw new IOException("Invalid value");
        if (code.equals("006=0") && read("00600", 2) != 2)
            throw new IOException("PBP must be active");
        if (read(code, max) == value) return value;
        String command = String.format(Locale.ROOT, "5b%s%03d", code, value);
        String ack = exchange(command);
        if (!ack.equals("5600+") && !ack.equals(command)) throw new IOException("Write unconfirmed");
        int actual = read(code, max);
        if (actual != value) throw new IOException("Monitor reports " + actual + " after write");
        return actual;
    }

    public void close() {
        connection.releaseInterface(iface);
        connection.close();
    }
}
