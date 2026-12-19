import Foundation
import CoreLocation
import Combine
import UIKit

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let firebaseBaseURL = "https://pharma-tracker-77d70-default-rtdb.europe-west1.firebasedatabase.app"
    
    @Published var isTracking = false
    @Published var statusText = "غير متصل"
    @Published var driverId = UserDefaults.standard.string(forKey: "driverId") ?? ""
    @Published var driverName = UserDefaults.standard.string(forKey: "driverName") ?? ""
    @Published var plateNumber = UserDefaults.standard.string(forKey: "plateNumber") ?? ""
    @Published var lastLat: Double = 0
    @Published var lastLng: Double = 0
    @Published var lastAlertMessage: String? = nil
    @Published var showAlert = false
    
    private var alertTimer: Timer?
    private var lastAlertId = ""
    
    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
    }
    
    func startShift(name: String, plate: String) {
        self.driverName = name
        self.plateNumber = plate
        if driverId.isEmpty {
            driverId = "drv_" + String(Int(Date().timeIntervalSince1970))
            UserDefaults.standard.set(driverId, forKey: "driverId")
        }
        UserDefaults.standard.set(name, forKey: "driverName")
        UserDefaults.standard.set(plate, forKey: "plateNumber")
        
        manager.requestAlwaysAuthorization()
        manager.startUpdatingLocation()
        isTracking = true
        statusText = "متوقف"
        
        startAlertPolling()
    }
    
    func stopShift() {
        manager.stopUpdatingLocation()
        isTracking = false
        statusText = "تم إنهاء الوردية"
        alertTimer?.invalidate()
        sendStatusUpdate(status: "offline")
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        lastLat = loc.coordinate.latitude
        lastLng = loc.coordinate.longitude
        
        let speedKmh = max(0, loc.speed * 3.6)
        statusText = speedKmh > 2.0 ? "متحرك" : "متوقف"
        
        sendLocationToFirebase(lat: lastLat, lng: lastLng, speed: speedKmh)
    }
    
    private func sendLocationToFirebase(lat: Double, lng: Double, speed: Double) {
        guard !driverId.isEmpty,
              let url = URL(string: "\(firebaseBaseURL)/drivers/\(driverId).json") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload: [String: Any] = [
            "name": driverName,
            "plate": plateNumber,
            "lat": lat,
            "lng": lng,
            "speed": speed,
            "status": statusText,
            "active": isTracking,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000)
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        URLSession.shared.dataTask(with: request).resume()
    }
    
    private func sendStatusUpdate(status: String) {
        guard !driverId.isEmpty,
              let url = URL(string: "\(firebaseBaseURL)/drivers/\(driverId).json") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = ["active": false, "status": status]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        URLSession.shared.dataTask(with: request).resume()
    }
    
    func uploadRoutePhoto(image: UIImage, completion: @escaping (Bool) -> Void) {
        guard !driverId.isEmpty,
              let imageData = image.jpegData(compressionQuality: 0.4),
              let url = URL(string: "\(firebaseBaseURL)/photos/\(driverId).json") else {
            completion(false)
            return
        }
        
        let base64 = "data:image/jpeg;base64," + imageData.base64EncodedString()
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let payload: [String: Any] = [
            "driverName": driverName,
            "plate": plateNumber,
            "image": base64,
            "timestamp": Int(Date().timeIntervalSince1970 * 1000)
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        URLSession.shared.dataTask(with: request) { _, resp, err in
            DispatchQueue.main.async {
                completion(err == nil)
            }
        }.resume()
    }
    
    private func startAlertPolling() {
        alertTimer?.invalidate()
        alertTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: true) { [weak self] _ in
            self?.checkManagerAlerts()
        }
    }
    
    private func checkManagerAlerts() {
        guard !driverId.isEmpty,
              let url = URL(string: "\(firebaseBaseURL)/alerts/\(driverId).json") else { return }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let message = json["message"] as? String,
                  let ts = json["timestamp"] as? Int else { return }
            
            let alertId = "\(ts)"
            if alertId != self?.lastAlertId {
                self?.lastAlertId = alertId
                DispatchQueue.main.async {
                    self?.lastAlertMessage = message
                    self?.showAlert = true
                }
            }
        }.resume()
    }
}
