import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'package:real_estate_ffi/real_estate_ffi.dart' as re;

import 'src/app_copy.dart';
import 'src/app_theme.dart';
import 'src/app_types.dart';
import 'src/listing_text.dart';
import 'src/text_utils.dart';

void main() {
  runApp(const ValuatorApp());
}

class ValuatorApp extends StatelessWidget {
  const ValuatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ارزشیاب ملک | Property Valuer',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppPalette get p => context.palette;

  final _quick = TextEditingController();
  final _city = TextEditingController(text: 'تهران');
  final _size = TextEditingController(text: '100');
  final _land = TextEditingController();
  final _rooms = TextEditingController(text: '2');
  final _year = TextEditingController(text: '1395');
  final _floor = TextEditingController(text: '3');
  final _totalFloors = TextEditingController();
  final _unitsPerFloor = TextEditingController();
  final _neighborhood = TextEditingController();

  re.RealEstateModel? _model;
  re.RealEstatePrediction? _prediction;
  String? _modelError;
  String? _formError;
  bool _loadingModel = true;
  bool _calculating = false;

  bool _fa = true;
  PropertyKind _kind = PropertyKind.apartment;
  TriState _elevator = TriState.yes;
  TriState _parking = TriState.yes;
  TriState _storage = TriState.unknown;
  TriState _balcony = TriState.unknown;
  TriState _pool = TriState.unknown;
  TriState _rebuilt = TriState.unknown;
  TriState _businessDeed = TriState.unknown;

  AppCopy get _copy => AppCopy(fa: _fa);

  static const Map<String, String> _cityNamesFa = {
    'tehran': 'تهران',
    'karaj': 'کرج',
    'mashhad': 'مشهد',
    'isfahan': 'اصفهان',
    'shiraz': 'شیراز',
    'tabriz': 'تبریز',
    'ahvaz': 'اهواز',
    'qom': 'قم',
    'rasht': 'رشت',
    'kish': 'کیش',
    'yazd': 'یزد',
    'kerman': 'کرمان',
    'qazvin': 'قزوین',
    'urmia': 'ارومیه',
    'hamedan': 'همدان',
    'arak': 'اراک',
  };

  @override
  void initState() {
    super.initState();
    _loadModel();
  }

  Future<void> _loadModel() async {
    try {
      final model = await re.RealEstateModel.fromAsset();
      if (!mounted) {
        model.dispose();
        return;
      }
      setState(() {
        _model = model;
        _loadingModel = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _modelError = error.toString();
        _loadingModel = false;
      });
    }
  }

  @override
  void dispose() {
    _model?.dispose();
    _quick.dispose();
    _city.dispose();
    _size.dispose();
    _land.dispose();
    _rooms.dispose();
    _year.dispose();
    _floor.dispose();
    _totalFloors.dispose();
    _unitsPerFloor.dispose();
    _neighborhood.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _numberText(num value) {
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
    return _fa ? toPersianDigits(text) : text;
  }

  void _applyQuick() {
    final copy = _copy;
    try {
      final draft = parseListingText(
        _quick.text,
        missingSizeMessage: copy.quickTextMissingSize,
      );
      setState(() {
        _formError = null;
        if (draft.city != null) {
          _city.text = _fa
              ? (_cityNamesFa[draft.city] ?? draft.city!)
              : draft.city!;
        }
        if (draft.size != null) {
          _size.text = _numberText(draft.size!);
        }
        if (draft.rooms != null) {
          _rooms.text = _numberText(draft.rooms!);
        }
        if (draft.year != null) {
          _year.text = _numberText(draft.year!);
        }
        if (draft.floor != null) {
          _floor.text = _numberText(draft.floor!);
        }
        if (draft.propertyKind != null) {
          _kind = draft.propertyKind!;
        }
        if (draft.elevator != null) {
          _elevator = draft.elevator!;
        }
        if (draft.parking != null) {
          _parking = draft.parking!;
        }
        if (draft.storage != null) {
          _storage = draft.storage!;
        }
      });
      _snack(copy.quickTextApplied);
    } on ListingParseException catch (error) {
      setState(() => _formError = error.message);
    }
  }

  int _triStateValue(TriState state) => switch (state) {
    TriState.unknown => re.RealEstateModel.unknownInt,
    TriState.yes => 1,
    TriState.no => 0,
  };

  Future<void> _predict() async {
    final copy = _copy;
    final model = _model;
    if (model == null) {
      return;
    }

    final size = parseLooseNumber(_size.text);
    if (size == null || size <= 0) {
      setState(() => _formError = copy.sizeRequired);
      return;
    }
    final city = _city.text.trim();
    if (city.isEmpty) {
      setState(() => _formError = copy.cityRequired);
      return;
    }

    double? landSize;
    if (_land.text.trim().isNotEmpty) {
      landSize = parseLooseNumber(_land.text);
      if (landSize == null || landSize <= 0) {
        setState(() => _formError = copy.invalidLandSize);
        return;
      }
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _calculating = true;
      _formError = null;
      _prediction = null;
    });
    await Future<void>.delayed(Duration.zero);

    try {
      final prediction = model.predict(
        city: city,
        buildingSize: size,
        landSize: landSize,
        neighborhood: _neighborhood.text.trim().isEmpty
            ? null
            : _neighborhood.text.trim(),
        property: _kind.slug,
        rooms: parseLooseInt(_rooms.text) ?? re.RealEstateModel.unknownInt,
        constructionYear: parseLooseInt(_year.text) ?? 0,
        floor: parseLooseInt(_floor.text) ?? re.RealEstateModel.unknownFloor,
        totalFloors:
            parseLooseInt(_totalFloors.text) ?? re.RealEstateModel.unknownInt,
        unitPerFloor:
            parseLooseInt(_unitsPerFloor.text) ?? re.RealEstateModel.unknownInt,
        elevator: _triStateValue(_elevator),
        parking: _triStateValue(_parking),
        warehouse: _triStateValue(_storage),
        balcony: _triStateValue(_balcony),
        pool: _triStateValue(_pool),
        rebuilt: _triStateValue(_rebuilt),
        businessDeed: _triStateValue(_businessDeed),
        language: _fa ? re.RealEstateLanguage.fa : re.RealEstateLanguage.en,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _prediction = prediction;
        _calculating = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _formError = error.toString();
        _calculating = false;
      });
    }
  }

  void _reset() {
    setState(() {
      _quick.clear();
      _city.text = _fa ? 'تهران' : 'tehran';
      _size.text = '100';
      _land.clear();
      _rooms.text = '2';
      _year.text = '1395';
      _floor.text = '3';
      _totalFloors.clear();
      _unitsPerFloor.clear();
      _neighborhood.clear();
      _kind = PropertyKind.apartment;
      _elevator = TriState.yes;
      _parking = TriState.yes;
      _storage = TriState.unknown;
      _balcony = TriState.unknown;
      _pool = TriState.unknown;
      _rebuilt = TriState.unknown;
      _businessDeed = TriState.unknown;
      _formError = null;
      _prediction = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final copy = _copy;
    return Directionality(
      textDirection: _fa ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(copy),
                    const SizedBox(height: 22),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final input = _inputPanel(copy);
                        final output = _outputPanel(copy);
                        if (constraints.maxWidth < 900) {
                          return Column(
                            children: [
                              input,
                              const SizedBox(height: 18),
                              output,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: input),
                            const SizedBox(width: 20),
                            Expanded(flex: 5, child: output),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    _footer(copy),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppCopy copy) {
    final brand = Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [p.heroFrom, p.heroTo],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: p.heroTo.withValues(alpha: 0.3),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            Icons.home_work_rounded,
            color: p.onHero,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy.appName,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                copy.appTagline,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: p.inkSoft),
              ),
            ],
          ),
        ),
      ],
    );

    final toggle = _languageToggle(copy);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              brand,
              const SizedBox(height: 14),
              Align(alignment: AlignmentDirectional.centerStart, child: toggle),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: brand),
            toggle,
          ],
        );
      },
    );
  }

  Widget _languageToggle(AppCopy copy) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.paperDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _languageButton(copy.languagePersian, _fa, () {
            if (!_fa) {
              setState(() => _fa = true);
            }
          }),
          _languageButton('English', !_fa, () {
            if (_fa) {
              setState(() => _fa = false);
            }
          }),
        ],
      ),
    );
  }

  Widget _languageButton(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? p.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: p.ink.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? p.ink : p.inkSoft,
          ),
        ),
      ),
    );
  }

  Widget _inputPanel(AppCopy copy) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeading(
            icon: Icons.tune_rounded,
            title: copy.inputTitle,
            subtitle: copy.inputSubtitle,
          ),
          const SizedBox(height: 18),
          _quickBox(copy),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 18),
          _sectionLabel(copy.city),
          const SizedBox(height: 10),
          _fieldPair(
            _field(_city, copy.city, hint: copy.cityHint),
            _field(_neighborhood, copy.neighborhood),
          ),
          const SizedBox(height: 12),
          _fieldPair(
            _field(
              _size,
              copy.size,
              hint: '100',
              suffix: copy.sizeSuffix,
              keyboardType: TextInputType.number,
            ),
            _field(
              _land,
              copy.landSize,
              hint: copy.landSizeHint,
              suffix: copy.sizeSuffix,
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 22),
          _sectionLabel(copy.propertyType),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _choice(
                copy.apartment,
                _kind == PropertyKind.apartment,
                () => setState(() => _kind = PropertyKind.apartment),
              ),
              _choice(
                copy.villa,
                _kind == PropertyKind.villa,
                () => setState(() => _kind = PropertyKind.villa),
              ),
              _choice(
                copy.presell,
                _kind == PropertyKind.presell,
                () => setState(() => _kind = PropertyKind.presell),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _fieldPair(
            _field(_rooms, copy.rooms, keyboardType: TextInputType.number),
            _field(
              _year,
              copy.year,
              hint: copy.yearHint,
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 12),
          _fieldTriple(
            _field(_floor, copy.floor, keyboardType: TextInputType.number),
            _field(
              _totalFloors,
              copy.totalFloors,
              hint: copy.totalFloorsHint,
              keyboardType: TextInputType.number,
            ),
            _field(
              _unitsPerFloor,
              copy.unitsPerFloor,
              hint: copy.unitsPerFloorHint,
              keyboardType: TextInputType.number,
            ),
          ),
          const SizedBox(height: 22),
          _sectionLabel(copy.amenities),
          const SizedBox(height: 12),
          _amenities(copy),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _model == null || _calculating ? null : _predict,
            child: _calculating
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(copy.predicting),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_graph_rounded, size: 20),
                      const SizedBox(width: 8),
                      Text(copy.predict),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(onPressed: _reset, child: Text(copy.reset)),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: p.inkFaint,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  copy.localModelNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: p.inkFaint,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickBox(AppCopy copy) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.brandSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.brand.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: p.brand,
              ),
              const SizedBox(width: 8),
              Text(
                copy.quickLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.brand,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _quick,
            minLines: 1,
            maxLines: 3,
            textDirection: _fa ? TextDirection.rtl : TextDirection.ltr,
            decoration: InputDecoration(
              hintText: copy.quickHint,
              fillColor: p.surface,
              suffixIcon: IconButton(
                tooltip: copy.applyText,
                onPressed: _applyQuick,
                icon: Icon(Icons.arrow_forward_rounded, size: 20),
              ),
            ),
            onSubmitted: (_) => _applyQuick(),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final example in copy.exampleList.take(2))
                ActionChip(
                  label: Text(example, style: TextStyle(fontSize: 11.5)),
                  onPressed: () {
                    _quick.text = example;
                    _applyQuick();
                  },
                ),
              TextButton(onPressed: _applyQuick, child: Text(copy.applyText)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _amenities(AppCopy copy) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final items = <Widget>[
          _amenityRow(copy.elevator, _elevator, (value) {
            setState(() => _elevator = value);
          }),
          _amenityRow(copy.parking, _parking, (value) {
            setState(() => _parking = value);
          }),
          _amenityRow(copy.storage, _storage, (value) {
            setState(() => _storage = value);
          }),
          _amenityRow(copy.balcony, _balcony, (value) {
            setState(() => _balcony = value);
          }),
          _amenityRow(copy.pool, _pool, (value) {
            setState(() => _pool = value);
          }),
          _amenityRow(copy.rebuilt, _rebuilt, (value) {
            setState(() => _rebuilt = value);
          }),
          _amenityRow(copy.businessDeed, _businessDeed, (value) {
            setState(() => _businessDeed = value);
          }),
        ];

        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in items) SizedBox(width: width, child: item),
          ],
        );
      },
    );
  }

  Widget _amenityRow(
    String label,
    TriState value,
    ValueChanged<TriState> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: p.inkSoft,
          ),
        ),
        const SizedBox(height: 6),
        SegmentedButton<TriState>(
          segments: [
            ButtonSegment(value: TriState.unknown, label: Text(_copy.unknown)),
            ButtonSegment(value: TriState.yes, label: Text(_copy.has)),
            ButtonSegment(value: TriState.no, label: Text(_copy.hasNot)),
          ],
          selected: {value},
          showSelectedIcon: false,
          onSelectionChanged: (selection) => onChanged(selection.first),
          style: const ButtonStyle(
            visualDensity: VisualDensity(horizontal: -2, vertical: -2),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
            textStyle: WidgetStatePropertyAll(
              TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _outputPanel(AppCopy copy) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SectionHeading(
                  icon: Icons.query_stats_rounded,
                  title: copy.outputTitle,
                  subtitle: copy.outputSubtitle,
                ),
              ),
              const SizedBox(width: 10),
              _statusBadge(copy),
            ],
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: _outputBody(copy),
          ),
        ],
      ),
    );
  }

  Widget _outputBody(AppCopy copy) {
    final (key, child) = _loadingModel
        ? ('loading-model', _loadingState(copy.loadingTitle))
        : _modelError != null
        ? ('model-error', _errorState(copy.modelLoadError, _modelError!))
        : _calculating
        ? ('calculating', _loadingState(copy.calculatingTitle))
        : _formError != null
        ? ('form-error', _errorState(copy.errorTitle, _formError!))
        : _prediction == null
        ? ('empty', _emptyState(copy))
        : ('result', _result(copy, _prediction!));
    return KeyedSubtree(key: ValueKey(key), child: child);
  }

  Widget _statusBadge(AppCopy copy) {
    final (label, color) = _loadingModel
        ? (copy.modelLoading, p.accent)
        : _modelError != null
        ? (copy.modelError, p.danger)
        : (copy.modelReady, p.brand);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(AppCopy copy) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 420),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: p.brandSoft,
              shape: BoxShape.circle,
              border: Border.all(color: p.brand.withValues(alpha: 0.16)),
            ),
            child: Icon(
              Icons.insights_rounded,
              size: 38,
              color: p.brand,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            copy.emptyTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            copy.emptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.7,
              color: p.inkSoft,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: p.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  copy.howItWorks,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.inkSoft,
                  ),
                ),
                const SizedBox(height: 12),
                _step('۱', copy.stepOne),
                const SizedBox(height: 10),
                _step('۲', copy.stepTwo),
                const SizedBox(height: 10),
                _step('۳', copy.stepThree),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _step(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.brandSoft,
            shape: BoxShape.circle,
            border: Border.all(color: p.brand.withValues(alpha: 0.22)),
          ),
          child: Text(
            number,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: p.brand,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.55,
                color: p.inkSoft,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _loadingState(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 52),
      child: Column(
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
          const SizedBox(height: 16),
          Text(
            label,
            style: TextStyle(fontSize: 13, color: p.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _errorState(String title, String detail) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.dangerSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.danger.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: p.danger,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: TextStyle(
              fontSize: 12,
              height: 1.65,
              color: p.danger,
            ),
          ),
        ],
      ),
    );
  }

  Widget _result(AppCopy copy, re.RealEstatePrediction prediction) {
    final label = _fa ? prediction.labelFa : prediction.labelEn;
    final hasTypical =
        prediction.typicalLow.isFinite &&
        prediction.typicalHigh.isFinite &&
        prediction.typicalHigh > prediction.typicalLow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [p.heroFrom, p.heroTo],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: p.heroTo.withValues(alpha: 0.28),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.predictedRange,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.onHero.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  _copyButton(copy, () => _copyResult(copy, prediction)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                copy.localize(label),
                style: TextStyle(
                  fontSize: 22,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: p.onHero,
                ),
              ),
              if (hasTypical) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.onHero.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '${copy.typicalBandTitle}: '
                    '${copy.formatRange(prediction.typicalLow, prediction.typicalHigh)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.onHero.withValues(alpha: 0.86),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  copy.typicalBandHint,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: p.onHero.withValues(alpha: 0.55),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 30,
                runSpacing: 12,
                children: [
                  _metric(
                    copy.rangeProbability,
                    copy.formatPercent(prediction.probability),
                  ),
                  _metric(
                    copy.estimatedPrice,
                    copy.formatToman(prediction.estimatedPrice),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          copy.distribution,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          copy.distributionHint,
          style: TextStyle(fontSize: 11.5, color: p.inkFaint),
        ),
        const SizedBox(height: 14),
        for (final range in prediction.ranges)
          _probabilityBar(copy, range, prediction.classId),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.accentSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.accent.withValues(alpha: 0.16)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: p.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  copy.resultNote,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.65,
                    color: p.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _copyButton(AppCopy copy, VoidCallback onTap) {
    return Tooltip(
      message: copy.copyResult,
      child: Material(
        color: p.onHero.withValues(alpha: 0.12),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(
              Icons.copy_rounded,
              size: 15,
              color: p.onHero.withValues(alpha: 0.92),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _copyResult(
    AppCopy copy,
    re.RealEstatePrediction prediction,
  ) async {
    final label = _fa ? prediction.labelFa : prediction.labelEn;
    final hasTypical =
        prediction.typicalLow.isFinite &&
        prediction.typicalHigh.isFinite &&
        prediction.typicalHigh > prediction.typicalLow;
    final buffer = StringBuffer();
    if (hasTypical) {
      buffer
        ..writeln(
          '${copy.typicalBandTitle}: '
          '${copy.formatRange(prediction.typicalLow, prediction.typicalHigh)}',
        )
        ..writeln('${copy.modelRange}: ${copy.localize(label)}');
    } else {
      buffer.writeln('${copy.predictedRange}: ${copy.localize(label)}');
    }
    buffer
      ..writeln(
        '${copy.confidence}: ${copy.formatPercent(prediction.probability)}',
      )
      ..writeln(
        '${copy.estimatedPrice}: ${copy.formatToman(prediction.estimatedPrice)}',
      )
      ..writeln()
      ..writeln(copy.distribution);
    for (final range in prediction.ranges) {
      final name = _fa ? range.labelFa : range.labelEn;
      buffer.writeln(
        '• ${copy.localize(name)} — ${copy.formatPercent(range.probability)}',
      );
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(copy.copied)));
  }

  Widget _metric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: p.onHero.withValues(alpha: 0.68),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: p.onHero,
          ),
        ),
      ],
    );
  }

  Widget _probabilityBar(AppCopy copy, re.PriceRange range, int bestClass) {
    final isBest = range.classId == bestClass;
    final label = _fa ? range.labelFa : range.labelEn;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (isBest) ...[
                Icon(Icons.check_circle_rounded, size: 14, color: p.brand),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  copy.localize(label),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isBest ? FontWeight.w700 : FontWeight.w500,
                    color: isBest ? p.ink : p.inkSoft,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                copy.formatPercent(range.probability),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isBest ? p.brand : p.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: range.probability.clamp(0.0, 1.0),
              ),
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 8,
                backgroundColor: p.brand.withValues(alpha: 0.14),
                color: isBest
                    ? p.brand
                    : p.brand.withValues(alpha: 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(AppCopy copy) {
    return Column(
      children: [
        Text(
          copy.footerNote,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: p.inkFaint),
        ),
        const SizedBox(height: 2),
        Text(
          copy.dataNote,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: p.inkFaint),
        ),
        const SizedBox(height: 10),
        Text(
          'v1.0.0',
          style: TextStyle(
            fontSize: 10,
            color: p.inkFaint.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: p.inkSoft,
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    String? suffix,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: _fa ? TextDirection.rtl : TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
      ),
    );
  }

  Widget _fieldPair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 440) {
          return Column(children: [first, const SizedBox(height: 12), second]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _fieldTriple(Widget first, Widget second, Widget third) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            children: [
              first,
              const SizedBox(height: 12),
              second,
              const SizedBox(height: 12),
              third,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
            const SizedBox(width: 10),
            Expanded(child: third),
          ],
        );
      },
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? p.brand : p.inkSoft,
      ),
      selectedColor: p.brandSoft,
      backgroundColor: p.surfaceMuted,
      side: BorderSide(
        color: selected
            ? p.brand.withValues(alpha: 0.45)
            : p.line,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.line),
        boxShadow: [
          BoxShadow(
            color: p.shadow.withValues(alpha: 0.35),
            blurRadius: 26,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: p.brandSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: p.brand),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.55,
                    color: p.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
