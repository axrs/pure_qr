/// The text that `TextModel` reads before each text.
///
/// Do not change this text. It is a part of the format: a change makes all the codes before it unreadable.
const kTextPrimer =
    'BEGIN:VCARD\nVERSION:3.0\nN:Smith;John\nFN:John Smith\nORG:Company\nTITLE:Manager\nTEL:+1 555 0123\n'
    'EMAIL:info@example.com\nURL:https://www.example.com\nADR:;;Main Street;City;;1000;Country\nEND:VCARD\n'
    'BEGIN:VEVENT\nSUMMARY:Meeting\nDTSTART:20250101T120000Z\nDTEND:20261231T235959Z\nLOCATION:Room\nEND:VEVENT\n'
    'WIFI:T:WPA;S:Guest;P:password;;\nWIFI:S:Home;T:WPA;P:network;H:false;;\ngeo:0.0,0.0\ntel:+44 20 \nsms:+61 4\n'
    'mailto:hello@gmail.com?subject=Hello&body=\n{"id":1,"name":"value","type":"item","url":"","code":""}\n'
    'the and that have with this from they will your what there which about when make like time just know take people '
    'into year good some could them other than then look only come over think also back after work first well even want '
    'because these give most are for you not can all was one our out has more new please open scan here code menu order '
    'ticket number table welcome thank you visit website online shop street road north south east west '
    'The quick brown fox jumps over the lazy dog. This is a test. Please contact us for more information.\n'
    'der die das und ist für über nicht mit von auf ein eine Straße Grüße schön größe für den Sie wir haben zu '
    'le la les des et est été à pour une dans vous nous avec être très où ça français merci bienvenue s\'il vous plaît '
    'el los las que por para con una está más año español gracias información teléfono dirección número '
    'de het een van voor niet met zijn wij jouw onze meer welkom não você são também por favor obrigado é '
    'il che per non sono più perché città grazie\n'
    'ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789 HTTPS://WWW.EXAMPLE.COM/ ID-0000 SN:1234567890 LOT EXP REF INV\n'
    '1f8a-4b3c-9d2e-7a60 0a1b2c3d4e5f 550e8400-e29b-41d4-a716-446655440000\n'
    'https://maps.google.com/maps?q=\nhttps://youtu.be/\nhttps://www.youtube.com/watch?v=\nhttps://www.instagram.com/\n'
    'https://www.facebook.com/\nhttps://www.linkedin.com/in/\nhttps://wa.me/\nhttps://t.me/\nhttps://bit.ly/\n'
    'https://twitter.com/\nhttps://play.google.com/store/apps/details?id=com.\nhttps://apps.apple.com/app/id\n'
    'https://docs.google.com/forms/d/e/\nhttps://en.wikipedia.org/wiki/\nhttp://www.\nhttps://github.com/\n'
    'https://example.co.uk/products/item?id=100&ref=qr&page=1\nhttps://www.example.org/index.html\n'
    'https://shop.example.net/en/product/\nhttps://app.example.io/login?token=\n'
    'https://www.example.com/menu?utm_source=qr&utm_medium=print&utm_campaign=\nhttps://www.';
