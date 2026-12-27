package art.vitaly.displaystudio;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

final class Ddc {
    interface Bus {
        void transfer(int address, boolean read, boolean stop, byte[] bytes) throws IOException;
    }
    private final Bus bus;
    final byte[] edid;

    Ddc(Bus bus) throws IOException {
        this.bus = bus;
        edid = identify();
    }

    private byte[] identify() throws IOException {
        byte[] data = new byte[128];
        bus.transfer(0x50, false, false, new byte[]{0});
        bus.transfer(0x50, true, true, data);
        int sum = 0;
        for (byte b : data) sum += b;
        if ((sum & 255) != 0 || !Arrays.equals(Arrays.copyOf(data, 8),
                new byte[]{0,-1,-1,-1,-1,-1,-1,0})) throw new IOException("Invalid EDID");
        return data;
    }

    String name() {
        for (int i = 54; i < 126; i += 18) {
            if (edid[i] == 0 && edid[i+1] == 0 && edid[i+3] == (byte)0xfc) {
                String label = new String(edid, i+5, 13, StandardCharsets.US_ASCII).trim();
                if (!label.isEmpty()) return label;
            }
        }
        return "DDC/CI";
    }

    double ratio() {
        int w = (edid[56] & 255) + ((edid[58] & 240) << 4);
        int h = (edid[59] & 255) + ((edid[61] & 240) << 4);
        if ((edid[54] != 0 || edid[55] != 0) && w > 0 && h > 0) return (double)w/h;
        if (edid[21] != 0 && edid[22] != 0) return (double)(edid[21]&255)/(edid[22]&255);
        return 16.0/9;
    }

    static int code(String id) {
        switch (id) {
            case "brightness": return 0x10;
            case "contrast": return 0x12;
            case "red": return 0x16;
            case "green": return 0x18;
            case "blue": return 0x1a;
            case "volume": return 0x62;
            default: return -1;
        }
    }

    private void send(int... payload) throws IOException {
        byte[] data = new byte[payload.length + 3];
        data[0] = 0x51;
        data[1] = (byte)(0x80 | payload.length);
        for (int i=0; i<payload.length; i++) data[i+2] = (byte)payload[i];
        byte check = 0x6e;
        for (byte b : data) check ^= b;
        data[data.length-1] = check;
        bus.transfer(0x37, false, true, data);
        try { Thread.sleep(60); }
        catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IOException("DDC interrupted", e);
        }
    }

    int access(String id, Integer wanted) throws IOException {
        int key = code(id);
        if (key < 0 || (wanted != null && (wanted < 0 || wanted > 100)))
            throw new IOException("Invalid DDC setting");
        send(1, key);
        byte[] data = new byte[11];
        bus.transfer(0x37, true, true, data);
        byte check = 0x50;
        for (byte b : data) check ^= b;
        if (check != 0 || data[0] != 0x6e || data[1] != (byte)0x88 ||
                data[2] != 2 || data[4] != key) throw new IOException("Invalid DDC reply");
        if (data[3] != 0) throw new IOException("Unsupported VCP");
        int max = ((data[6]&255)<<8) | (data[7]&255);
        int raw = ((data[8]&255)<<8) | (data[9]&255);
        if (max == 0 || raw > max) throw new IOException("Invalid DDC range");
        int current = (raw*100 + max/2)/max;
        if (wanted == null || current == wanted) return current;
        if (!Arrays.equals(edid, identify())) throw new IOException("Display changed");
        int target = (wanted*max + 50)/100;
        send(3, key, target >> 8, target);
        int result = access(id, null);
        if (result != wanted) throw new IOException("Write unconfirmed");
        return result;
    }
}
