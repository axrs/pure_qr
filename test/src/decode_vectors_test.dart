// As a test file, we can ignore the use of print
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:dart_pmqr/dart_pmqr.dart';
import 'package:test/test.dart';

import 'test_utils.dart';

void main() {
  const decoded = {
    'blurred': {
      'image007.jpg': ['https://www.surveymonkey.com/s/TheClubatLAS_T3'],
      'image011.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image012.jpg': ['http://g.augme.com/1803'],
      'image013.jpg': ['http://g.augme.com/1803'],
      'image014.jpg': ['http://flydulles.com/survey'],
      'image018.jpg': ['Version 1 QR'],
      'image025.jpg': ['http://www.boschautoparts.com/qr/icon.aspx'],
      'image029.jpg': ['http://goo.gl/ErBxV'],
      'image030.jpg': ['http://goo.gl/ErBxV'],
      'image033.jpg': ['http://www.bestekmall.com/'],
      'image039.jpg': ['GH64-05708A'],
      'image041.jpg': ['GH69-28945C'],
      'image043.jpg': ['https://www.facebook.com/Lethmik/'],
      'image044.jpg': ['https://www.facebook.com/Lethmik/'],
    },
    'bright_spots': {
      'image004.jpg': ['Version 1 QR', 'Version 2 QR Code Test Image'],
      'image006.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image007.jpg': ['Version 2 QR Code Test Image'],
      'image009.jpg': ['Version 1 QR'],
      'image011.jpg': ['Version 1 QR'],
      'image028.jpg': ['Version 2 QR Code Test Image'],
      'image029.jpg': ['Version 2 QR Code Test Image'],
    },
    'brightness': {
      'image006.jpg': ['Version 2 QR Code Test Image'],
      'image007.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image009.jpg': ['Version 1 QR'],
      'image015.jpg': ['Version 1 QR'],
      'image016.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
        'Version 2 QR Code Test Image',
      ],
      'image017.jpg': ['Version 1 QR'],
      'image027.jpg': ['Version 2 QR Code Test Image'],
      'image028.jpg': ['Version 2 QR Code Test Image'],
    },
    'close': {
      'image029.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image030.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image036.jpg': ['VERSION 2 8CM'],
    },
    'curved': {
      'image008.jpg': ['http://albtsn.com/ugtezn8'],
      'image009.jpg': ['http://albtsn.com/ugtezn8'],
      'image015.jpg': ['hudson'],
      'image022.jpg': ['Test 03'],
      'image025.jpg': ['正宗铁观音茶叶 乐品乐茶 \nhttp://detail.tmall.com/item.htm?id=13996190738'],
      'image027.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image028.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image030.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image031.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image033.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image038.jpg': ['IPN:J68574-001 D/C:2017/10/13'],
      'image045.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image046.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image048.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image049.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image050.jpg': ['https://www.facebook.com/Lethmik/'],
    },
    'damaged': {
      'image002.jpg': ['are', 'Enough'],
      'image003.jpg': ['kooTEK'],
      'image004.jpg': ['kooTEK'],
      'image019.jpg': ['PETERABELES041.PremierSubaruFremont.com'],
    },
    'glare': {
      'image003.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image006.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image007.jpg': ['http://www.boschautoparts.com/qr/icon.aspx'],
      'image020.jpg': ['https://goo.gl/forms/ofwmcoJn1qN6HPb72'],
      'image022.jpg': ['https://goo.gl/forms/ofwmcoJn1qN6HPb72'],
      'image027.jpg': ['http://uqr.me/acgovdehvehicles'],
      'image029.jpg': ['https://goo.gl/forms/ofwmcoJn1qN6HPb72'],
      'image035.jpg': ['http://bit.ly/l5qo2F?r=qr'],
      'image040.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image043.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
        null,
      ],
      'image047.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image049.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
      'image050.jpg': [
        'http://www.youtube.com/watch?v=7qa6Bho4OyM&feature=share&list=PLk13TE2t32tgRCVo0q8tTB1CyZyMDQCNH&index=10',
      ],
    },
    'high_version': {
      'image031.jpg': [
        'QR code (abbreviated from Quick Response Code) is the trademark for a type of matrix barcode (or two-dimensional barcode) first designed in 1994 for the automotive industry in Japan.[1] A barcode is a machine-readable optical label that contains information about the item to which it is attached. In practice, QR codes often contain data for a locator, identifier, or tracker that points to a website or application. A QR code uses four standardized encoding modes (numeric, alphanumeric, byte/binary, and kanji) to store data efficiently; extensions may also be used.[2]\n\nThe Quick Response system became popular outside the automotive industry due to its fast readability and greater storage capacity compared to standard UPC barcodes. Applications include product tracking, item identification, time tracking, document management, and general marketing.[3]',
      ],
      'image032.jpg': [
        'QR code (abbreviated from Quick Response Code) is the trademark for a type of matrix barcode (or two-dimensional barcode) first designed in 1994 for the automotive industry in Japan.[1] A barcode is a machine-readable optical label that contains information about the item to which it is attached. In practice, QR codes often contain data for a locator, identifier, or tracker that points to a website or application. A QR code uses four standardized encoding modes (numeric, alphanumeric, byte/binary, and kanji) to store data efficiently; extensions may also be used.[2]\n\nThe Quick Response system became popular outside the automotive industry due to its fast readability and greater ',
      ],
    },
    'lots': {
      'image001.jpg': ['Test 03', 'Enough'],
      'image005.jpg': ['are', 'Test 01'],
    },
    'monitor': <String, List<String>>{},
    'nominal': {
      'image005.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"171227103636638907587520201AZ"}}'],
      'image006.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"171227103636638907587520201AZ"}}'],
      'image007.jpg': ['http://www.facebook.com/LangersJuice'],
      'image008.jpg': ['http://www.facebook.com/LangersJuice'],
      'image009.jpg': ['http://www.facebook.com/LangersJuice'],
      'image010.jpg': ['http://www.facebook.com/LangersJuice'],
      'image011.jpg': ['http://www.facebook.com/LangersJuice'],
      'image012.jpg': ['http://www.lonelyplanet.com/'],
      'image013.jpg': ['http://www.lonelyplanet.com/'],
      'image014.jpg': ['http://www.lonelyplanet.com/'],
      'image015.jpg': ['http://www.lonelyplanet.com/'],
      'image020.jpg': ['http://www.teagoetz.com/'],
      'image021.jpg': ['http://www.teagoetz.com/'],
      'image022.jpg': ['http://www.teagoetz.com/'],
      'image023.jpg': ['http://www.teagoetz.com/'],
      'image024.jpg': ['https://mobile-now.us/?l=10043659'],
      'image025.jpg': ['http://onramp.ehi.com/HYUN/ACNT/4SE/US/?v=KMHCT4AE3GU107709'],
      'image026.jpg': ['0555506635839349055557'],
      'image027.jpg': ['0555506635839349055557'],
      'image029.jpg': ['0555506635839349055557'],
      'image030.jpg': ['http://onramp.ehi.com/HYUN/ACNT/4SE/US/?v=KMHCT4AE3GU107709'],
      'image033.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image034.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image035.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image036.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image037.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image038.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image039.jpg': ['http://weixin.qq.com/r/FnUnPxnE2kSlrV1c9yAE'],
      'image040.jpg': ['https://www.instagram.com/lethmik/'],
      'image041.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image045.jpg': ['http://www.boschautoparts.com/qr/icon.aspx'],
      'image046.jpg': ['http://www.boschautoparts.com/qr/icon.aspx'],
      'image047.jpg': ['http://www.boschautoparts.com/qr/icon.aspx'],
      'image048.jpg': ['http://bit.ly/l5qo2F?r=qr'],
      'image049.jpg': ['65729741957'],
      'image050.jpg': ['65729741957'],
      'image051.jpg': ['http://goo.gl/ErBxV'],
      'image052.jpg': ['http://goo.gl/ErBxV'],
      'image053.jpg': ['http://goo.gl/ErBxV'],
      'image055.jpg': ['http://www.bestekmall.com/'],
      'image057.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"180410194824527404022960201AZ"}}', null],
      'image058.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"180410194824527404022960201AZ"}}'],
      'image059.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"180410194824527404022960201AZ"}}'],
      'image060.jpg': ['http://www.bestekmall.com/'],
      'image061.jpg': ['{"lastNode":"OAK5","cids":{"pkey":"180410194824527404022960201AZ"}}'],
      'image062.jpg': [
        'http://www.postalexperience.com/pos?mt=4&sc=840-5940-0244-002-00006-80522-02',
      ],
      'image063.jpg': [
        'http://www.postalexperience.com/pos?mt=4&sc=840-5940-0244-002-00006-80522-02',
      ],
      'image064.jpg': [
        'http://www.postalexperience.com/pos?mt=4&sc=840-5940-0244-002-00006-80522-02',
      ],
      'image065.jpg': ['GH69-28945C'],
    },
    'noncompliant': <String, List<String>>{},
    'pathological': <String, List<String>>{},
    'perspective': {
      'image001.jpg': ['TEST 10 CM'],
      'image002.jpg': ['TEST 10 CM'],
      'image003.jpg': ['TEST 10 CM'],
      'image004.jpg': ['TEST 10 CM'],
      'image005.jpg': ['TEST 10 CM'],
      'image006.jpg': ['TEST 10 CM'],
      'image007.jpg': ['TEST 10 CM'],
      'image017.jpg': ['TEST 10 CM'],
      'image018.jpg': ['TEST 10 CM'],
      'image019.jpg': ['TEST 10 CM'],
      'image020.jpg': ['TEST 10 CM'],
      'image021.jpg': ['TEST 10 CM'],
      'image022.jpg': ['TEST 10 CM'],
    },
    'rotations': {
      'image002.jpg': ['Version 1 QR'],
      'image003.jpg': ['Version 1 QR'],
      'image004.jpg': ['Version 1 QR'],
      'image008.jpg': ['Version 2 QR Code Test Image'],
      'image009.jpg': ['Version 2 QR Code Test Image'],
      'image010.jpg': ['Version 2 QR Code Test Image'],
      'image011.jpg': ['Version 2 QR Code Test Image'],
      'image012.jpg': ['Version 1 QR'],
      'image015.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image016.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image017.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image018.jpg': [
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image019.jpg': [
        'Version 1 QR',
        'ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789 ABC 123456789',
      ],
      'image023.jpg': ['Version 2 QR Code Test Image'],
      'image024.jpg': ['Version 2 QR Code Test Image'],
      'image034.jpg': ['Version 2 QR Code Test Image'],
      'image039.jpg': ['Version 2 QR Code Test Image'],
      'image040.jpg': ['Version 2 QR Code Test Image'],
      'image044.jpg': ['Version 2 QR Code Test Image'],
    },
    'shadows': {
      'image001.jpg': ['Version 1 QR'],
      'image003.jpg': ['Version 1 QR'],
      'image004.jpg': ['Version 2 QR Code Test Image'],
      'image007.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image008.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
      'image009.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01', null],
      'image014.jpg': ['HTTPS://NUTS.COM/QR/retail_piece/51707477?sku=7030-01'],
    },
  };

  const exclude = [
    'blurred/image025.jpg',
    'curved/image015.jpg',
    'curved/image022.jpg',
    'curved/image049.jpg',
    'glare/image050.jpg',
    'nominal/image020.jpg',
    'nominal/image021.jpg',
    'nominal/image022.jpg',
    'nominal/image023.jpg',
    'nominal/image055.jpg',
    'perspective/image001.jpg',
    'perspective/image002.jpg',
    'perspective/image003.jpg',
    'perspective/image004.jpg',
    'perspective/image005.jpg',
    'perspective/image006.jpg',
    'perspective/image007.jpg',
    'rotations/image017.jpg',
    'rotations/image018.jpg',
    'rotations/image023.jpg',
    'rotations/image040.jpg',
    'shadows/image007.jpg',
    'shadows/image008.jpg',
  ];

  const vectorPath = 'test/vectors/boofcv-v3/detection';

  group('Decoding vectors', () {
    for (final category in decoded.keys) {
      test(category, () {
        final categoryData = decoded[category]!;
        final dir = Directory('$vectorPath/$category');
        if (!dir.existsSync()) {
          print('Directory not found: ${dir.path}');
          return;
        }

        final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList();

        for (final file in files) {
          final fileName = file.path.split('/').last;
          final relativePath = '$category/$fileName';

          if (exclude.any(relativePath.endsWith)) {
            continue;
          }

          final expectedList = categoryData[fileName];
          if (expectedList == null) continue;

          final qrImage = readJPEG(file.path);
          String? result;
          try {
            result = QrDecoder.decode(qrImage).text;
          } on Exception catch (_) {}

          expect(
            expectedList.contains(result),
            isTrue,
            reason: 'Failed to decode $relativePath. Expected one of $expectedList but got $result',
          );
        }
      });
    }
  });
}
