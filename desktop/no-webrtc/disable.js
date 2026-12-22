for (const name of ["RTCPeerConnection", "webkitRTCPeerConnection", "RTCIceTransport", "RTCPeerConnectionIceEvent"]) {
  Object.defineProperty(window, name, {value: undefined, configurable: false, writable: false});
}
