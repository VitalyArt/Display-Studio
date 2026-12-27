package art.vitaly.displaystudio;

import android.hardware.usb.*;
import java.io.IOException;

// i2c-tiny-usb vendor requests, compatible with the Linux adapter protocol.
final class TinyUsb implements Ddc.Bus, AutoCloseable {
    private final UsbDeviceConnection connection;
    private boolean begin = true;

    static boolean matches(UsbDevice d) {
        return (d.getVendorId() == 0x0403 && d.getProductId() == 0xc631)
            || (d.getVendorId() == 0x1c40 && d.getProductId() == 0x0534);
    }

    TinyUsb(UsbManager manager, UsbDevice device) throws IOException {
        if (!matches(device) || device.getInterfaceCount() == 0) throw new IOException("Unknown adapter");
        connection = manager.openDevice(device);
        if (connection == null) throw new IOException("Cannot open USB adapter");
        if (!connection.claimInterface(device.getInterface(0), false)) {
            close();
            throw new IOException("USB adapter busy");
        }
    }

    @Override public void transfer(int address, boolean read, boolean stop, byte[] bytes) throws IOException {
        // EDID offset + read form one transaction, with BEGIN only on the first message.
        int command = 4 | (begin ? 1 : 0) | (stop ? 2 : 0);
        int count = connection.controlTransfer(read ? 0xc1 : 0x41, command, read ? 1 : 0,
            address, bytes, bytes.length, 1000);
        byte[] status = new byte[1];
        if (count != bytes.length || connection.controlTransfer(0xc1, 3, 0, 0, status, 1, 1000) != 1
                || status[0] != 1) throw new IOException("I²C transfer failed");
        begin = stop;
    }

    @Override public void close() { connection.close(); }
}
