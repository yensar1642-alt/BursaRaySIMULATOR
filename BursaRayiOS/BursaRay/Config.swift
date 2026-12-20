import UIKit

/// Tüm ayarlar tek yerde. Oyun dosyalarına dokunmadan davranışı buradan değiştirebilirsiniz.
enum Config {
    /// Oyun, `bursaray://game/index.html` adresinden uygulama paketinin içindeki `Game` klasöründen servis edilir.
    static let scheme = "bursaray"
    static let host = "game"
    static let gameFolder = "Game"
    static var startURL: URL { URL(string: "\(scheme)://\(host)/index.html")! }

    /// Unity şablonunun arka plan rengi (#1F1F20) ile aynı.
    static let backgroundColor = UIColor(red: 31 / 255, green: 31 / 255, blue: 32 / 255, alpha: 1)

    /// true: oyun yüzeyi çentik / yuvarlak köşe / ana ekran çubuğunun dışında kalır (dokunma güvenliği).
    /// false: kenardan kenara tam ekran (içerik çentiğin altına girebilir).
    static let respectSafeArea = true

    /// true: yalnızca yatay. false: yatay + dikey.
    static let landscapeOnly = false

    /// Oyunun render çözünürlüğü için üst sınır (devicePixelRatio). iPhone'larda yerel değer 3'tür;
    /// 2.0 görüntüyü biraz yumuşatır ama GPU yükünü yaklaşık yarıya indirir. Keskinlik için 3.0 yapın.
    static let maxPixelRatio: CGFloat = 2.0

    /// Oyunun ilk karesi gelmezse yükleniyor göstergesi bu süre sonra kendiliğinden kapanır.
    static let loadingTimeout: TimeInterval = 45
}
