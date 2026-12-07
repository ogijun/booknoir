import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["isbn", "start", "stop", "video", "message"]

  async connect() {
    this.startTarget.hidden = true
    if (!navigator.mediaDevices?.getUserMedia) return

    const connection = new AbortController()
    this.connection = connection
    try {
      const read = await this.reader()
      if (connection.signal.aborted) return

      this.read = read
      this.startTarget.hidden = false
    } catch {
      // The manual ISBN form remains available if the decoder cannot load.
    }
  }

  disconnect() {
    this.connection?.abort()
    this.stop()
  }

  async start() {
    if (!this.read || this.scan) return

    const scan = new AbortController()
    this.scan = scan
    this.startTarget.hidden = true
    this.stopTarget.hidden = false
    this.messageTarget.textContent = ""

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: "environment" } }
      })
      if (scan.signal.aborted) {
        stream.getTracks().forEach(track => track.stop())
        return
      }

      this.videoTarget.srcObject = stream
      this.videoTarget.hidden = false
      await this.videoTarget.play()
      await this.scanFrame(scan.signal)
    } catch {
      if (!scan.signal.aborted) {
        this.stop()
        this.messageTarget.textContent = "カメラで読み取れませんでした。ISBN を入力してください。"
      }
    }
  }

  stop() {
    this.scan?.abort()
    this.scan = null
    clearTimeout(this.timer)
    this.videoTarget.srcObject?.getTracks().forEach(track => track.stop())
    this.videoTarget.srcObject = null
    this.videoTarget.hidden = true
    this.stopTarget.hidden = true
    this.startTarget.hidden = !this.read
  }

  async scanFrame(signal) {
    if (signal.aborted) return

    try {
      if (this.videoTarget.readyState >= HTMLMediaElement.HAVE_CURRENT_DATA) {
        const codes = await this.read(this.videoTarget)
        if (signal.aborted) return

        const isbn = codes.find(code => /^97[89]\d{10}$/.test(code))
        if (isbn) {
          this.stop()
          this.isbnTarget.value = isbn
          this.element.requestSubmit()
          return
        }
      }
      this.timer = setTimeout(() => this.scanFrame(signal), 150)
    } catch {
      if (!signal.aborted) {
        this.stop()
        this.startTarget.hidden = true
        this.messageTarget.textContent = "バーコードを読み取れませんでした。ISBN を入力してください。"
      }
    }
  }

  async reader() {
    if ("BarcodeDetector" in window) {
      try {
        const formats = await window.BarcodeDetector.getSupportedFormats()
        if (formats.includes("ean_13")) {
          const detector = new window.BarcodeDetector({ formats: ["ean_13"] })
          return async video => (await detector.detect(video)).map(result => result.rawValue)
        }
      } catch {
        // Try the WebAssembly reader if the browser detector is unavailable.
      }
    }

    const { prepareZXingModule, readBarcodes } = await import("zxing-wasm")
    await prepareZXingModule({
      overrides: { locateFile: () => "/vendor/zxing-wasm/zxing_reader.wasm" },
      fireImmediately: true
    })

    const canvas = document.createElement("canvas")
    const context = canvas.getContext("2d", { willReadFrequently: true })
    return async video => {
      canvas.width = video.videoWidth
      canvas.height = video.videoHeight
      context.drawImage(video, 0, 0)
      const image = context.getImageData(0, 0, canvas.width, canvas.height)
      const results = await readBarcodes(image, { formats: ["EAN13"] })
      return results.map(result => result.text)
    }
  }
}
