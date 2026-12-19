import SwiftUI

struct ContentView: View {
    @EnvironmentObject var locationManager: LocationManager
    @State private var nameInput = ""
    @State private var plateInput = ""
    @State private var showCamera = false
    @State private var photoStatus = ""
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Text("متتبع الصيادلة المصريين")
                        .font(.title2).bold()
                        .foregroundColor(.blue)
                    Text("تطبيق المندوب - iOS")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top)
                
                VStack(alignment: .trailing, spacing: 12) {
                    TextField("اسم المندوب", text: $nameInput)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .multilineTextAlignment(.trailing)
                    
                    TextField("رقم الموتوسيكل", text: $plateInput)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .multilineTextAlignment(.trailing)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                
                HStack {
                    Text(locationManager.statusText)
                        .bold()
                        .foregroundColor(locationManager.isTracking ? .green : .red)
                    Spacer()
                    Text(":الحالة الحالية")
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(10)
                
                if !locationManager.isTracking {
                    Button(action: {
                        locationManager.startShift(name: nameInput.isEmpty ? "مندوب" : nameInput,
                                                   plate: plateInput.isEmpty ? "غير محدد" : plateInput)
                    }) {
                        Text("بدء الوردية والتتبع")
                            .bold()
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                } else {
                    Button(action: {
                        locationManager.stopShift()
                    }) {
                        Text("إنهاء الوردية")
                            .bold()
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    
                    Button(action: {
                        showCamera = true
                    }) {
                        Text("📸 تصوير خط السير وإرساله")
                            .bold()
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                }
                
                if !photoStatus.isEmpty {
                    Text(photoStatus)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding()
            .onAppear {
                nameInput = locationManager.driverName
                plateInput = locationManager.plateNumber
            }
            .alert(isPresented: $locationManager.showAlert) {
                Alert(title: Text("تنبيه من المدير"),
                      message: Text(locationManager.lastAlertMessage ?? ""),
                      dismissButton: .default(Text("تم")))
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { image in
                    photoStatus = "جاري رفع الصورة..."
                    locationManager.uploadRoutePhoto(image: image) { success in
                        photoStatus = success ? "تم إرسال صورة خط السير بنجاح" : "فشل رفع الصورة"
                    }
                }
            }
        }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    var onImagePicked: (UIImage) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onImagePicked(img)
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}
