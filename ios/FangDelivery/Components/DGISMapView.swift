import SwiftUI
import MapKit

// MARK: - 2GIS raster tiles (HD, 512px images drawn into 256pt tiles → sharp on Retina)
final class DGISTileOverlay: MKTileOverlay {
    init() {
        super.init(urlTemplate: nil)
        canReplaceMapContent = true   // Apple base map is not loaded at all
        minimumZ = 2
        maximumZ = 19
        tileSize = CGSize(width: 256, height: 256)
    }

    override func url(forTilePath path: MKTileOverlayPath) -> URL {
        let server = (path.x + path.y) % 4
        return URL(string: "https://tile\(server).maps.2gis.com/tiles?x=\(path.x)&y=\(path.y)&z=\(path.z)&v=1&ts=online_hd")!
    }
}

// MARK: - Map view with the 2GIS base map
struct DGISMapView: UIViewRepresentable {
    let initialRegion: MKCoordinateRegion
    /// Set to move the camera; reset to nil after the move starts
    @Binding var targetRegion: MKCoordinateRegion?
    var onMoveStart: () -> Void = {}
    var onMoveEnd: (CLLocationCoordinate2D) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        map.showsCompass = false
        map.showsScale = false
        map.pointOfInterestFilter = .excludingAll
        map.isPitchEnabled = false
        map.isRotateEnabled = false
        map.setCameraZoomRange(MKMapView.CameraZoomRange(minCenterCoordinateDistance: 150), animated: false)
        map.addOverlay(DGISTileOverlay(), level: .aboveLabels)
        map.setRegion(initialRegion, animated: false)

        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.parent = self
        if let target = targetRegion {
            map.setRegion(target, animated: true)
            DispatchQueue.main.async { targetRegion = nil }
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: DGISMapView
        init(_ parent: DGISMapView) { self.parent = parent }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tiles = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tiles)
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            parent.onMoveStart()
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            parent.onMoveEnd(mapView.centerCoordinate)
        }
    }
}
