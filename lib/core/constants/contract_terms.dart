/// Her kira sözleşmesinin PDF'ine basılan standart genel şartlar.
///
/// Türk Borçlar Kanunu'nun konut kiralarına ilişkin hükümlerinin sade bir
/// özetidir; tarafların seçtiği özel şartlardan ayrı olarak listelenir.
abstract final class ContractTerms {
  static const List<String> general = [
    'Kiracı, kiralananı özenle kullanmak ve komşulara saygı göstermekle '
        'yükümlüdür (TBK m. 316).',
    'Kira bedeli her ay sözleşmede belirtilen ödeme gününde, ev sahibinin '
        'IBAN hesabına veya belirtilen ödeme yöntemiyle ödenir.',
    'Kira bedelindeki artış yılda bir kez yapılabilir; artış oranı bir önceki '
        'kira yılının TÜFE 12 aylık ortalamasını geçemez (TBK m. 344).',
    'Güvence bedeli (depozito) en fazla üç aylık kira bedeli kadardır ve '
        'sözleşme sonunda kiralananın hasarsız teslimi halinde iade edilir '
        '(TBK m. 342).',
    'Kiracı, sözleşmenin bitiminden en az 15 gün önce bildirimde bulunmadıkça '
        'sözleşme aynı koşullarla bir yıl uzamış sayılır (TBK m. 347).',
    'Kiracı, ev sahibinin yazılı izni olmadan kiralananı başkasına '
        'kiralayamaz ve kullanım hakkını devredemez (TBK m. 322).',
  ];

  /// PDF'in altındaki bilgilendirme notu.
  static const String digitalNotice =
      'Bu belge Kira Asistanı uygulamasında elektronik ortamda oluşturulmuş '
      've taraflarca ekrana atılan imzalarla onaylanmıştır. e-Devlet kira '
      'sözleşmesi tescilinin yerine geçmez.';
}
