import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

// The booth hub's QR: the event's coupon short link for this game, so scans it drives are counted
// apart from the booth's other touchpoints. Plain black on white, low error correction for the
// fewest modules, and drawn at exactly `moduleScale` pixels per module with a `quietModules` light
// margin, which the hub shows 1:1 with nearest filtering.
let defaultURL = "https://coderabbit.link/aidevnyc-26-booth-arcade"
let moduleScale = 3
let quietModules = 2
let scriptDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let projectDirectory = scriptDirectory.deletingLastPathComponent().deletingLastPathComponent()
let defaultOutput = projectDirectory.appendingPathComponent("Assets/booth/booth_qr.png").path
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : defaultOutput
let value = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : defaultURL

let filter = CIFilter.qrCodeGenerator()
filter.message = Data(value.utf8)
filter.correctionLevel = "L"
guard let symbol = filter.outputImage,
		let cgImage = CIContext().createCGImage(symbol, from: symbol.extent) else {
	fatalError("Could not generate QR code")
}

// Read the generator's one-pixel-per-module image, then trim whatever margin it adds.
let source = NSBitmapImageRep(cgImage: cgImage)
func dark(_ x: Int, _ y: Int) -> Bool {
	(source.colorAt(x: x, y: y)?.usingColorSpace(.deviceGray)?.whiteComponent ?? 1) < 0.5
}
let darkCells = (0..<source.pixelsHigh).flatMap { y in (0..<source.pixelsWide).map { (x: $0, y: y) } }
	.filter { dark($0.x, $0.y) }
guard let left = darkCells.map(\.x).min(), let right = darkCells.map(\.x).max(),
		let top = darkCells.map(\.y).min(), let bottom = darkCells.map(\.y).max(),
		right - left == bottom - top else {
	fatalError("Unexpected QR code shape")
}
let modules = right - left + 1
let side = (modules + 2 * quietModules) * moduleScale

guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side,
		bitsPerSample: 8, samplesPerPixel: 1, hasAlpha: false, isPlanar: false,
		colorSpaceName: .deviceWhite, bytesPerRow: side, bitsPerPixel: 8),
		let pixels = bitmap.bitmapData else {
	fatalError("Could not allocate the QR bitmap")
}
for y in 0..<side {
	for x in 0..<side {
		let column = x / moduleScale - quietModules
		let row = y / moduleScale - quietModules
		let inside = column >= 0 && row >= 0 && column < modules && row < modules
		pixels[y * side + x] = inside && dark(left + column, top + row) ? 0 : 255
	}
}
guard let png = bitmap.representation(using: .png, properties: [:]) else {
	fatalError("Could not encode QR code as PNG")
}
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output) for \(value): \(modules) modules, \(side)x\(side) px")
