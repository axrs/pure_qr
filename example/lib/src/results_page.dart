import 'package:material_ui/material_ui.dart';

import 'captured.dart';
import 'code_type.dart';
import 'detail_page.dart';
import 'format.dart';
import 'overlay.dart';
import 'result_image.dart';
import 'scan_controller.dart';

/// The filters of the list.
enum _Filter { all, inView, links, wifi, text }

/// The list of the codes that the app read, with a search and filters.
class ResultsPage extends StatefulWidget {
  /// Creates the list of [controller].
  const ResultsPage({required this.controller, super.key});

  /// The controller of the camera and the decoder.
  final ScanController controller;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  String _query = '';
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final all = controller.captured.codes;
      final codes = all.where(_matches).toList();
      final now = DateTime.now();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Captured codes'),
          actions: [
            IconButton(
              tooltip: 'Clear the list',
              onPressed: all.isEmpty ? null : controller.clearCaptured,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SearchBar(
                hintText: 'Search the text',
                leading: const Icon(Icons.search),
                onChanged: (value) => setState(() => _query = value.toLowerCase()),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                spacing: 8,
                children: [
                  for (final filter in _Filter.values)
                    FilterChip(
                      label: Text(_labelOf(filter, all)),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: codes.isEmpty
                  ? const Center(child: Text('No codes yet.'))
                  : ListView.builder(
                      itemCount: codes.length,
                      itemBuilder: (context, index) => _CodeTile(code: codes[index], controller: controller, now: now),
                    ),
            ),
            _Summary(controller: controller),
          ],
        ),
      );
    },
  );

  bool _matches(CapturedCode code) {
    if (_query.isNotEmpty && !code.text.toLowerCase().contains(_query)) return false;
    return switch (_filter) {
      _Filter.all => true,
      _Filter.inView => widget.controller.inView.any((result) => result.key == code.key),
      _Filter.links => code.kind == CodeKind.link,
      _Filter.wifi => code.kind == CodeKind.wifi,
      _Filter.text => code.kind == CodeKind.text,
    };
  }

  String _labelOf(_Filter filter, List<CapturedCode> all) => switch (filter) {
    _Filter.all => 'All · ${all.length}',
    _Filter.inView => 'In view · ${widget.controller.inView.length}',
    _Filter.links => 'Links',
    _Filter.wifi => 'Wi-Fi',
    _Filter.text => 'Text',
  };
}

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.code, required this.controller, required this.now});

  final CapturedCode code;
  final ScanController controller;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final result = code.latest.qr;
    final image = result?.resultImage;
    final isInView = controller.inView.any((other) => other.key == code.key);
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: image == null
            ? SizedBox.square(
                dimension: 48,
                child: Icon(code.type.group == CodeGroup.barcode ? Icons.barcode_reader : Icons.qr_code_2),
              )
            : ResultImageView(image: image, size: 48),
      ),
      title: Text(code.text, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          code.type.label,
          if (result != null) 'v${result.version} · ${eccLetter(result.ecc)} · mask ${result.mask}',
          formatMs(code.decodeMs),
        ].join(' · '),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '×${code.reads}',
            style: TextStyle(color: isInView ? newCodeColor : null, fontWeight: FontWeight.w500),
          ),
          Text(ageOf(code.lastSeen, now), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DetailPage(controller: controller, codeKey: code.key),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.controller});

  final ScanController controller;

  @override
  Widget build(BuildContext context) {
    final codes = controller.captured.codes;
    final reads = codes.fold(0, (sum, code) => sum + code.reads);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        ),
        child: Row(
          children: [
            Expanded(child: Text('${codes.length} codes · $reads reads')),
            Text('median ${formatMs(controller.stats.medianMs)}'),
          ],
        ),
      ),
    );
  }
}
