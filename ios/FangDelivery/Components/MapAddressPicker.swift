import SwiftUI
import MapKit
import CoreLocation

// MARK: - Picked map result
struct PickedMapAddress: Equatable {
    let address: String
    let coordinate: CLLocationCoordinate2D

    static func == (lhs: PickedMapAddress, rhs: PickedMapAddress) -> Bool {
        lhs.address == rhs.address
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

// MARK: - Current user location (one-shot)
final class UserLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum Outcome { case found(CLLocationCoordinate2D), denied, unavailable }

    private let manager = CLLocationManager()
    private var completion: ((Outcome) -> Void)?
    private var timeout: DispatchWorkItem?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestLocation(_ completion: @escaping (Outcome) -> Void) {
        self.completion = completion
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            start()
        default:
            finish(.denied)
        }
    }

    /// Keep listening until the first fix (requestLocation() gives up too early, especially indoors),
    /// but no longer than 15 s.
    private func start() {
        if let cached = manager.location, -cached.timestamp.timeIntervalSinceNow < 60 {
            finish(.found(cached.coordinate))
            return
        }
        manager.startUpdatingLocation()
        timeout?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.finish(.unavailable) }
        timeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard completion != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            start()
        case .denied, .restricted:
            finish(.denied)
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let c = locations.last?.coordinate { finish(.found(c)) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        switch (error as? CLError)?.code {
        case .locationUnknown:
            break // temporary: Core Location keeps trying, wait for the next update or the timeout
        case .denied:
            finish(.denied)
        default:
            finish(.unavailable)
        }
    }

    private func finish(_ outcome: Outcome) {
        timeout?.cancel()
        timeout = nil
        manager.stopUpdatingLocation()
        let callback = completion
        completion = nil
        DispatchQueue.main.async { callback?(outcome) }
    }
}

// MARK: - Map Address Picker (pin in the center, move the map)
struct MapAddressPicker: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var localizationManager = LocalizationManager.shared
    @StateObject private var locationProvider = UserLocationProvider()

    /// Where the map opens; Almaty center by default
    let initialCoordinate: CLLocationCoordinate2D?
    let onPick: (PickedMapAddress) -> Void

    private let initialRegion: MKCoordinateRegion
    @State private var targetRegion: MKCoordinateRegion? = nil
    @State private var centerCoordinate: CLLocationCoordinate2D
    @State private var resolvedAddress: String = ""
    @State private var isMoving = false
    @State private var isResolving = false
    @State private var resolveTask: Task<Void, Never>? = nil
    @State private var locationError: String? = nil   // localization key
    @State private var searchText = ""
    @State private var searchResults: [DGISClient.Place] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>? = nil
    @FocusState private var searchFocused: Bool

    static let almatyCenter = CLLocationCoordinate2D(latitude: 43.2389, longitude: 76.8897)

    init(initialCoordinate: CLLocationCoordinate2D?, onPick: @escaping (PickedMapAddress) -> Void) {
        self.initialCoordinate = initialCoordinate
        self.onPick = onPick
        let start = initialCoordinate ?? MapAddressPicker.almatyCenter
        _centerCoordinate = State(initialValue: start)
        initialRegion = MKCoordinateRegion(
            center: start,
            latitudinalMeters: initialCoordinate == nil ? 6000 : 600,
            longitudinalMeters: initialCoordinate == nil ? 6000 : 600
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DGISMapView(
                    initialRegion: initialRegion,
                    targetRegion: $targetRegion,
                    onMoveStart: {
                        if !isMoving {
                            withAnimation(.easeOut(duration: 0.15)) { isMoving = true }
                        }
                    },
                    onMoveEnd: { center in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isMoving = false }
                        centerCoordinate = center
                        resolveAddress(for: center)
                    }
                )
                .ignoresSafeArea(edges: .bottom)

                // Center pin
                VStack(spacing: 0) {
                    ZStack {
                        Circle()
                            .fill(AppColor.primary)
                            .frame(width: 34, height: 34)
                            .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 12, height: 12)
                    }
                    Rectangle()
                        .fill(AppColor.primary)
                        .frame(width: 3, height: 16)
                }
                .offset(y: isMoving ? -34 : -25)
                .allowsHitTesting(false)

                // Pin shadow on the ground
                Ellipse()
                    .fill(Color.black.opacity(0.25))
                    .frame(width: isMoving ? 6 : 10, height: 4)
                    .allowsHitTesting(false)

                VStack {
                    if DGISClient.shared.isEnabled { searchPanel }

                    Spacer()

                    HStack(alignment: .bottom) {
                        // 2GIS attribution (required by the map terms)
                        Text("© 2ГИС")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(AppColor.textPrimary.opacity(0.7))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.8))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .padding(.leading, 16)
                            .padding(.bottom, 12)
                        Spacer()
                        Button(action: centerOnUser) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(AppColor.primary)
                                .frame(width: 46, height: 46)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
                        }
                        .padding(.trailing, 16)
                        .padding(.bottom, 12)
                    }

                    bottomCard
                }
            }
            .navigationTitle(tr("map_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("cancel")) { dismiss() }
                        .tint(AppColor.textPrimary)
                }
            }
            .onAppear {
                resolveAddress(for: centerCoordinate)
            }
        }
    }

    // MARK: - 2GIS address search
    private var searchPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(AppColor.textMuted)
                TextField(tr("map_search_placeholder"), text: $searchText)
                    .font(.system(size: 15))
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onChange(of: searchText) { _, value in runSearch(value) }
                if isSearching {
                    ProgressView().scaleEffect(0.8)
                } else if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        searchResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(AppColor.textMuted)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            if searchFocused && !searchResults.isEmpty {
                Divider()
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(searchResults) { place in
                            Button { select(place) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "mappin.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundColor(AppColor.primary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(place.title)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(AppColor.textPrimary)
                                            .lineLimit(2)
                                        if !place.subtitle.isEmpty {
                                            Text(place.subtitle)
                                                .font(.system(size: 12))
                                                .foregroundColor(AppColor.textSecondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
        }
        .background(AppColor.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 3)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func runSearch(_ text: String) {
        searchTask?.cancel()
        guard text.trimmingCharacters(in: .whitespaces).count >= 2 else {
            searchResults = []
            isSearching = false
            return
        }
        isSearching = true
        let near = centerCoordinate
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if Task.isCancelled { return }
            let places = await DGISClient.shared.search(text, near: near)
            if Task.isCancelled { return }
            await MainActor.run {
                searchResults = places
                isSearching = false
            }
        }
    }

    private func select(_ place: DGISClient.Place) {
        searchFocused = false
        searchText = ""
        searchResults = []
        withAnimation(.easeInOut(duration: 0.5)) {
            targetRegion = MKCoordinateRegion(center: place.coordinate, latitudinalMeters: 400, longitudinalMeters: 400)
        }
    }

    // MARK: - Bottom card with the resolved address
    private var bottomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(AppColor.primary)
                    .frame(width: 36, height: 36)
                    .background(AppColor.primaryLight)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    if isMoving || isResolving {
                        Text(tr("locating_address"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.textSecondary)
                    } else if resolvedAddress.isEmpty {
                        Text(tr("address_not_found_short"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.primary)
                    } else {
                        Text(resolvedAddress)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(AppColor.textPrimary)
                            .lineLimit(2)
                    }
                    Text(locationError.map(tr) ?? tr("move_map_hint"))
                        .font(.system(size: 12))
                        .foregroundColor(AppColor.textSecondary)
                }
                Spacer(minLength: 0)
            }

            Button(action: confirm) {
                Text(tr("confirm_address"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(canConfirm ? AppColor.primary : AppColor.textMuted)
                    .clipShape(Capsule())
            }
            .disabled(!canConfirm)
        }
        .padding(20)
        .padding(.bottom, 12)
        .background(
            AppColor.cardBackground
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .shadow(color: Color.black.opacity(0.1), radius: 12, x: 0, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private var canConfirm: Bool {
        !isMoving && !isResolving && !resolvedAddress.isEmpty
    }

    // MARK: - Actions
    private func confirm() {
        onPick(PickedMapAddress(address: resolvedAddress, coordinate: centerCoordinate))
        dismiss()
    }

    private func centerOnUser() {
        locationProvider.requestLocation { outcome in
            switch outcome {
            case .denied:
                locationError = "location_denied"
            case .unavailable:
                locationError = "location_unavailable"
            case .found(let coordinate):
                locationError = nil
                withAnimation(.easeInOut(duration: 0.5)) {
                    targetRegion = MKCoordinateRegion(center: coordinate, latitudinalMeters: 500, longitudinalMeters: 500)
                }
            }
        }
    }

    private func resolveAddress(for coordinate: CLLocationCoordinate2D) {
        resolveTask?.cancel()
        isResolving = true
        resolveTask = Task {
            // Small debounce so quick consecutive pans don't spam the geocoder
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            let text = await MapAddressPicker.reverseGeocode(coordinate)
            if Task.isCancelled { return }
            await MainActor.run {
                resolvedAddress = text ?? ""
                isResolving = false
            }
        }
    }

    /// "Алматы, пр. Достык, 148"
    static func reverseGeocode(_ coordinate: CLLocationCoordinate2D) async -> String? {
        // 2GIS first, Apple as a fallback
        if let address = await DGISClient.shared.reverse(coordinate) { return address }
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let locale = Locale(identifier: LocalizationManager.shared.currentLanguage == .en ? "en_US" : "ru_RU")
        guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: locale).first else {
            return nil
        }
        var parts: [String] = []
        if let city = placemark.locality { parts.append(city) }
        if let street = placemark.thoroughfare {
            if let house = placemark.subThoroughfare {
                parts.append("\(street), \(house)")
            } else {
                parts.append(street)
            }
        } else if let name = placemark.name, !parts.contains(name) {
            parts.append(name)
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
