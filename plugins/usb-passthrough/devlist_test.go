package main

import (
	"bytes"
	"encoding/binary"
	"errors"
	"io"
	"reflect"
	"testing"
)

func TestReadDeviceList(t *testing.T) {
	var reply bytes.Buffer
	header := [12]byte{}
	binary.BigEndian.PutUint16(header[:2], usbipVersion)
	binary.BigEndian.PutUint16(header[2:4], devlistReply)
	binary.BigEndian.PutUint32(header[8:], 2)
	reply.Write(header[:])

	first, second := [usbipDeviceLen]byte{}, [usbipDeviceLen]byte{}
	copy(first[:], "USB device path with private serial number")
	copy(first[256:], "1-9")
	binary.BigEndian.PutUint16(first[300:], 0x05ac)
	binary.BigEndian.PutUint16(first[302:], 0x12a8)
	first[310], first[311] = 4, 2
	copy(second[256:], "2-1")
	binary.BigEndian.PutUint16(second[300:], 0x1209)
	binary.BigEndian.PutUint16(second[302:], 0x1234)
	second[310] = 1
	reply.Write(first[:])
	reply.Write(make([]byte, 8))
	reply.Write(second[:])

	want := []exportedDevice{{"1-9", "05ac", "12a8", 4}, {"2-1", "1209", "1234", 1}}
	got, err := readDeviceList(bytes.NewReader(reply.Bytes()))
	if err != nil || !reflect.DeepEqual(got, want) {
		t.Fatalf("readDeviceList = %#v, %v, want %#v", got, err, want)
	}

	truncated := reply.Bytes()[:reply.Len()-1]
	if _, err := readDeviceList(bytes.NewReader(truncated)); !errors.Is(err, io.ErrUnexpectedEOF) {
		t.Fatalf("readDeviceList with truncated descriptor = %v, want unexpected EOF", err)
	}
}
