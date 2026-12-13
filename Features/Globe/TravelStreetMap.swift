import MapKit
import SwiftUI

#if !targetEnvironment(simulator) && canImport(AMapFoundationKit) && canImport(MAMapKit)
import AMapFoundationKit
import MAMapKit
#endif

struct GlobeMapCenter: Equatable {
    let latitude: Double
    let longitude: Double
    var recenterRequest: UUID? = nil

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct TravelStreetMap: View {
    let center: GlobeMapCenter
    let markers: [StatsService.Marker]
    let selectedID: UUID?
    let onSelect: (UUID) -> Void
    let onMove: (GlobeMapCenter) -> Void
    let onZoomOut: () -> Void

    @AppStorage("gaodePrivacyConsent") private var consent = false
    @State private var showPrivacy = false
    @State private var providerFailed = false

    private let key = (Bundle.main.object(forInfoDictionaryKey: "AMapAPIKey") as? String ?? "")
        .trimmingCharacters(in: .whitespacesAndNewlines)

    private var canUseGaode: Bool {
        #if !targetEnvironment(simulator) && canImport(AMapFoundationKit) && canImport(MAMapKit)
        !providerFailed && AMapConfiguration.supports(
            apiKey: key,
            registeredBundleID: Bundle.main.object(forInfoDictionaryKey: "AMapAPIKeyBundleIdentifier") as? String,
            runningBundleID: Bundle.main.bundleIdentifier
        )
        #else
        false
        #endif
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            map.environment(\.colorScheme, .dark)
            VStack(alignment: .leading, spacing: 8) {
                Label(canUseGaode && consent ? "Gaode Map" : "Apple Maps · Fallback",
                      systemImage: "map")
                    .font(Lugglyph.Typeface.label)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .lugglyphGlass(in: Capsule())
                    .accessibilityAddTraits(.isHeader)
                if canUseGaode && !consent {
                    Button("Enable Gaode Map") { showPrivacy = true }
                        .font(Lugglyph.Typeface.supporting)
                        .padding(.horizontal, 12)
                        .frame(minHeight: Lugglyph.Size.minTouch)
                        .lugglyphGlass(in: Capsule(), interactive: true)
                        .buttonStyle(.plain)
                }
            }
            .foregroundStyle(Lugglyph.Palette.paperCream)
            .padding(Lugglyph.Spacing.sm)
        }
        .sheet(isPresented: $showPrivacy) {
            VStack(alignment: .leading, spacing: Lugglyph.Spacing.lg) {
                Text("Gaode Map").font(Lugglyph.Typeface.pageTitle)
                Text("Gaode provides the street map. When you open it, Gaode processes network and device information and the map area you view. Lugglyph does not ask for your current location.")
                    .font(Lugglyph.Typeface.body)
                Link("Gaode privacy policy", destination: URL(string: "https://lbs.amap.com/pages/privacy/")!)
                Button("Agree and use Gaode") {
                    consent = true
                    showPrivacy = false
                }
                .buttonStyle(LugglyphButtonStyle())
                Button("Keep Apple Maps") { showPrivacy = false }
                    .buttonStyle(LugglyphButtonStyle(kind: .quiet))
            }
            .padding(Lugglyph.Spacing.lg)
            .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder
    private var map: some View {
        #if !targetEnvironment(simulator) && canImport(AMapFoundationKit) && canImport(MAMapKit)
        if canUseGaode && consent {
            GaodeStreetMap(key: key, center: center, markers: markers, selectedID: selectedID,
                           onSelect: onSelect, onMove: onMove, onZoomOut: onZoomOut,
                           onFailure: { providerFailed = true })
        } else {
            appleMap
        }
        #else
        appleMap
        #endif
    }

    private var appleMap: some View {
        AppleStreetMap(center: center, markers: markers, selectedID: selectedID,
                       onSelect: onSelect, onMove: onMove, onZoomOut: onZoomOut)
    }
}

private struct AppleStreetMap: View {
    let center: GlobeMapCenter
    let markers: [StatsService.Marker]
    let selectedID: UUID?
    let onSelect: (UUID) -> Void
    let onMove: (GlobeMapCenter) -> Void
    let onZoomOut: () -> Void

    @State private var position: MapCameraPosition

    init(center: GlobeMapCenter, markers: [StatsService.Marker],
         selectedID: UUID?, onSelect: @escaping (UUID) -> Void,
         onMove: @escaping (GlobeMapCenter) -> Void, onZoomOut: @escaping () -> Void) {
        self.center = center
        self.markers = markers
        self.selectedID = selectedID
        self.onSelect = onSelect
        self.onMove = onMove
        self.onZoomOut = onZoomOut
        _position = State(initialValue: Self.initialPosition(center))
    }

    var body: some View {
        Map(position: $position, interactionModes: [.pan, .zoom]) {
            ForEach(markers) { marker in
                Annotation(marker.title, coordinate: CLLocationCoordinate2D(latitude: marker.latitude,
                                                                             longitude: marker.longitude),
                           anchor: .bottom) {
                    Button { onSelect(marker.id) } label: {
                        MapPlacePin(title: marker.title, color: marker.theme.color, selected: selectedID == marker.id)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(marker.title)
                    .accessibilityAddTraits(selectedID == marker.id ? .isSelected : [])
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .including([.museum, .nationalPark])))
        .mapControls {}
        .onChange(of: center) { _, value in position = Self.initialPosition(value) }
        .onMapCameraChange(frequency: .onEnd) { context in
            onMove(GlobeMapCenter(latitude: context.region.center.latitude,
                                  longitude: context.region.center.longitude))
            if position.positionedByUser && TravelMapScale.exitsAppleMap(latitudeSpan: context.region.span.latitudeDelta) {
                onZoomOut()
            }
        }
    }

    private static func initialPosition(_ center: GlobeMapCenter) -> MapCameraPosition {
        .region(MKCoordinateRegion(center: center.coordinate,
                                   span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)))
    }
}

private struct MapPlacePin: View {
    let title: String
    let color: Color
    let selected: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2.bold())
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.black.opacity(0.82), in: Capsule())
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: selected ? 34 : 24, weight: .bold))
                .foregroundStyle(color, .black)
                .shadow(color: .black.opacity(0.8), radius: 3, y: 2)
        }
        .fixedSize()
    }
}

#if !targetEnvironment(simulator) && canImport(AMapFoundationKit) && canImport(MAMapKit)
private struct GaodeStreetMap: UIViewRepresentable {
    let key: String
    let center: GlobeMapCenter
    let markers: [StatsService.Marker]
    let selectedID: UUID?
    let onSelect: (UUID) -> Void
    let onMove: (GlobeMapCenter) -> Void
    let onZoomOut: () -> Void
    let onFailure: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MAMapView {
        MAMapView.updatePrivacyShow(.didShow, privacyInfo: .didContain)
        MAMapView.updatePrivacyAgree(.didAgree)
        AMapServices.shared().apiKey = key
        AMapServices.shared().enableHTTPS = true

        let map = MAMapView(frame: .zero)
        map.delegate = context.coordinator
        map.mapType = .standardNight
        map.overrideUserInterfaceStyle = .dark
        map.showsCompass = false
        map.showsScale = false
        map.showsUserLocation = false
        map.isRotateEnabled = false
        map.isRotateCameraEnabled = false
        return map
    }

    func updateUIView(_ map: MAMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if center != coordinator.center {
            coordinator.center = center
            map.setCenter(Self.amapCoordinate(center.coordinate), animated: false)
            map.setZoomLevel(13, animated: false)
        }
        if coordinator.markers != markers {
            coordinator.markers = markers
            map.removeAnnotations(coordinator.annotations)
            coordinator.annotations = markers.map(DestinationAnnotation.init)
            map.addAnnotations(coordinator.annotations)
        }
        for pin in coordinator.annotations {
            if let view = map.view(for: pin) { coordinator.style(view, pin: pin) }
        }
    }

    private static func amapCoordinate(_ coordinate: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        AMapCoordinateConvert(coordinate, .GPS)
    }

    final class DestinationAnnotation: MAPointAnnotation {
        let id: UUID
        let pinTitle: String
        let color: Color

        init(_ marker: StatsService.Marker) {
            id = marker.id
            pinTitle = marker.title
            color = marker.theme.color
            super.init()
            coordinate = GaodeStreetMap.amapCoordinate(CLLocationCoordinate2D(latitude: marker.latitude,
                                                                              longitude: marker.longitude))
            title = marker.title
        }
    }

    final class Coordinator: NSObject, MAMapViewDelegate {
        fileprivate var parent: GaodeStreetMap
        var center: GlobeMapCenter?
        var markers: [StatsService.Marker]?
        fileprivate var annotations: [DestinationAnnotation] = []

        fileprivate init(_ parent: GaodeStreetMap) { self.parent = parent }

        func mapView(_ mapView: MAMapView!, regionDidChangeAnimated animated: Bool, wasUserAction: Bool) {
            let coordinate = mapView.centerCoordinate
            let converted = GaodeStreetMap.amapCoordinate(coordinate)
            parent.onMove(GlobeMapCenter(
                latitude: coordinate.latitude * 2 - converted.latitude,
                longitude: TravelMapScale.wrappedLongitude(coordinate.longitude * 2 - converted.longitude)
            ))
            if wasUserAction && TravelMapScale.exitsGaodeMap(zoomLevel: Double(mapView.zoomLevel)) {
                parent.onZoomOut()
            }
        }

        func mapView(_ mapView: MAMapView!, viewFor annotation: (any MAAnnotation)!) -> MAAnnotationView! {
            guard let destination = annotation as? DestinationAnnotation else { return nil }
            let identifier = "TravelDestination"
            let pin = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
                ?? MAAnnotationView(annotation: annotation, reuseIdentifier: identifier)!
            pin.annotation = annotation
            pin.canShowCallout = false
            style(pin, pin: destination)
            return pin
        }

        func style(_ view: MAAnnotationView, pin: DestinationAnnotation) {
            MainActor.assumeIsolated {
                let selected = parent.selectedID == pin.id
                let renderer = ImageRenderer(content: MapPlacePin(title: pin.pinTitle, color: pin.color, selected: selected))
                renderer.scale = 3
                view.image = renderer.uiImage
                view.centerOffset = CGPoint(x: 0, y: -(view.image?.size.height ?? 0) / 2)
                view.accessibilityLabel = pin.pinTitle
            }
        }

        func mapView(_ mapView: MAMapView!, didSelect view: MAAnnotationView!) {
            if let pin = view.annotation as? DestinationAnnotation {
                parent.onSelect(pin.id)
                mapView.deselectAnnotation(pin, animated: false)
            }
        }

        func mapViewDidFailLoadingMap(_ mapView: MAMapView!, withError error: (any Error)!) {
            parent.onFailure()
        }
    }
}
#endif
