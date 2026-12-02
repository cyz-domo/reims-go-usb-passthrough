package main

import (
	"bytes"
	"context"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"net"
	"strconv"
	"time"
)

const (
	defaultUSBIPPort = 3240
	// USB/IP 1.1.1, OP_REQ_DEVLIST / OP_REP_DEVLIST. DEVLIST never imports a device.
	usbipVersion   = 0x0111
	devlistRequest = 0x8005
	devlistReply   = 0x0005
	usbipDeviceLen = 312
)

type exportedDevice struct {
	BusID          string `json:"bus_id"`
	Vendor         string `json:"vendor"`
	Product        string `json:"product"`
	Configurations uint8  `json:"configurations"`
}

func exportedDevices(ctx context.Context, port uint16) ([]exportedDevice, error) {
	deadline := time.Now().Add(3 * time.Second)
	if end, ok := ctx.Deadline(); ok && end.Before(deadline) {
		deadline = end
	}
	dialer := net.Dialer{Deadline: deadline}
	conn, err := dialer.DialContext(ctx, "tcp4", net.JoinHostPort("127.0.0.1", strconv.Itoa(int(port))))
	if err != nil {
		return nil, err
	}
	defer conn.Close()
	if err := conn.SetDeadline(deadline); err != nil {
		return nil, err
	}
	request := [8]byte{}
	binary.BigEndian.PutUint16(request[:2], usbipVersion)
	binary.BigEndian.PutUint16(request[2:4], devlistRequest)
	if _, err := conn.Write(request[:]); err != nil {
		return nil, err
	}
	return readDeviceList(conn)
}

func readDeviceList(r io.Reader) ([]exportedDevice, error) {
	var header [12]byte
	if _, err := io.ReadFull(r, header[:]); err != nil {
		return nil, err
	}
	if binary.BigEndian.Uint16(header[:2]) != usbipVersion ||
		binary.BigEndian.Uint16(header[2:4]) != devlistReply ||
		binary.BigEndian.Uint32(header[4:8]) != 0 {
		return nil, errors.New("invalid USB/IP DEVLIST reply")
	}
	count := binary.BigEndian.Uint32(header[8:])
	if count > 1024 {
		return nil, errors.New("USB/IP device count out of range")
	}
	devices := make([]exportedDevice, 0, count)
	var desc [usbipDeviceLen]byte
	for range count {
		if _, err := io.ReadFull(r, desc[:]); err != nil {
			return nil, err
		}
		// Consume interface records so the next device starts at its descriptor.
		if _, err := io.CopyN(io.Discard, r, int64(desc[311])*4); err != nil {
			return nil, err
		}
		busID, _, _ := bytes.Cut(desc[256:288], []byte{0})
		// Do not copy the USB/IP path. Windows exporters may include a serial there.
		devices = append(devices, exportedDevice{
			BusID:          string(busID),
			Vendor:         fmt.Sprintf("%04x", binary.BigEndian.Uint16(desc[300:302])),
			Product:        fmt.Sprintf("%04x", binary.BigEndian.Uint16(desc[302:304])),
			Configurations: desc[310],
		})
	}
	return devices, nil
}
