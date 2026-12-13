-- Oturum 6 | Ödev: bir hafta önceyle karşılaştırma
-- Bu dosyayı siz dolduruyorsunuz. Çalıştırma, terminalde depo kökünden:
--   bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
-- Dosya kendi başına çalışır: ikinci kez çalıştığında aynı tabloyu verir.

-- Adım 1. lake.gold.kopru_haftalik tablosu
-- Kaynak: lake.gold.kopru_saatlik. Her köprü, gün ve saat için bir satır. Kolonlar:
--   kopru, tarih, saat, ort_arac  kaynak tablodaki gibi
--   gecen_hafta                   aynı köprüde, 7 gün önce, aynı saatteki ort_arac
--   fark                          ort_arac - gecen_hafta, bir ondalıkla
-- 7 gün önceki satırı olmayan satırlar tabloya girmez.
CREATE OR REPLACE TABLE lake.gold.kopru_haftalik
USING iceberg
AS
SELECT b.kopru, b.tarih, b.saat, b.ort_arac,
       g.ort_arac AS gecen_hafta,
       round(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
  ON  b.kopru = g.kopru
  AND b.saat  = g.saat
  AND g.tarih = date_sub(b.tarih, 7);

-- Adım 2. Bakım ekibinin sorusu: gece 03.00'te trafiği haftadan haftaya en çok oynayan köprü
-- Her köprü için saat 3 satırlarında fark'ın mutlak değerinin ortalaması (abs), büyükten küçüğe.
SELECT kopru, round(avg(abs(fark)), 1) AS ort_oynama
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_oynama DESC;

-- Performans notu. Her sorunun altındaki Cevap satırını doldurun; satırlar -- ile başlar.
-- 1. Spark Adım 1'deki join için hangi stratejiyi seçti? Planın hangi satırında gördünüz, neden bu stratejiyi seçti?
-- Cevap: Spark BroadcastHashJoin seçti; planda BroadcastExchange ve BroadcastHashJoin satırlarında görünüyor.
-- kopru_saatlik tablosu tek dosya, yaklaşık 207 KB; broadcast eşiği olan 10 MB'ın çok altında.
-- Bu yüzden tablonun bir kopyası her göreve gönderildi; iki tarafı da shuffle eden sort-merge gerekmedi.
-- 2. lake.gold.kopru_haftalik kaç dosyadan oluşuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: Tablo 1 dosyadan oluşuyor, ortalama 258,9 KB. Partition eklemezdim: tablo tek dosyaya rahatça sığıyor.
-- Uygulama 4'te günlük partition 207 KB'lık tabloyu 343 küçük dosyaya böldü ve yıllık sorguyu 0,5 sn'den 1,8 sn'ye yavaşlattı.
-- Partition ancak her parçada yüzlerce MB veri olduğunda kazandırır; burada yalnızca küçük dosya sorunu yaratır.
-- 3. Adım 2'nin sonucuna göre bakım ekibi geçen haftanın gece trafiğine hangi köprüde en az güvenebilir?
-- Cevap: Yavuz Sultan Selim Köprüsü. Gece 03.00'te trafiği haftadan haftaya ortalama 13,1 araç oynuyor;
-- bu, ikinci sıradaki Haliç Köprüsü'nün (7,2) yaklaşık iki katı. En güvenilir köprü Galata (4,5).
