package art.vitaly.displaystudio;

import java.io.IOException;
import java.util.Arrays;

public final class DdcTest implements Ddc.Bus {
    private int raw = 80, writes;
    private boolean changed, corrupt;

    public void transfer(int address, boolean read, boolean stop, byte[] data) {
        if (address == 0x50) {
            if (!read) {
                assert !stop && Arrays.equals(data, new byte[]{0});
                return;
            }
            Arrays.fill(data,1,7,(byte)255);
            data[10] = (byte)(changed ? 2 : 1);
            data[21] = 48;
            data[22] = 27;
            for (int i=0; i<127; i++) data[127] -= data[i];
            return;
        }
        assert address == 0x37 && stop;
        if (read) {
            byte[] response = {0x6e,(byte)0x88,2,0,16,0,0,(byte)200,0,(byte)raw};
            System.arraycopy(response,0,data,0,10);
            data[10] = 0x50;
            for (byte b : response) data[10] ^= b;
            if (corrupt) data[10]++;
        } else {
            byte check = 0x6e;
            for (byte b : data) check ^= b;
            assert check == 0 && data[0] == 0x51 && data[3] == 16;
            if (data[2] == 3) {
                assert data.length == 7 && data[4] == 0;
                raw = data[5]&255;
                writes++;
            } else assert data[2] == 1 && data.length == 5;
        }
    }
    public static void main(String[] args) throws Exception {
        DdcTest bus = new DdcTest();
        Ddc panel = new Ddc(bus);
        assert panel.ratio() == 16.0/9;
        assert panel.access("brightness",null) == 40;
        assert panel.access("brightness",75) == 75;
        assert bus.raw == 150 && bus.writes == 1;
        bus.corrupt = true;
        try { panel.access("brightness",25); throw new AssertionError(); } catch (IOException expected) {}
        bus.corrupt = false;
        bus.changed = true;
        try { panel.access("brightness",25); throw new AssertionError(); } catch (IOException expected) {}
        try { panel.access("kvm",1); throw new AssertionError(); } catch (IOException expected) {}
        assert bus.writes == 1;
    }
}
