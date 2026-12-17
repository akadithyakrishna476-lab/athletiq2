import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../widgets/onboarding_question_card.dart';

InputDecoration onboardingInputDecoration({
  required String label,
  required String hint,
  required IconData prefixIcon,
}) {
  final borderRadius = BorderRadius.circular(14);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: AppColors.mutedWhite),
    hintStyle: const TextStyle(color: AppColors.hintWhite),
    filled: true,
    fillColor: AppColors.inputFill,
    prefixIcon: Icon(prefixIcon, color: AppColors.electricBlueBright),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: const BorderSide(color: AppColors.inputBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: const BorderSide(color: AppColors.electricBlue, width: 1.8),
    ),
  );
}

/// Step 1: Full Name input.
class NameStepView extends StatelessWidget {
  const NameStepView({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return OnboardingQuestionCard(
      question: "What's your full name?",
      subtitle: "We'll personalize your AthletiQ training profile with it.",
      child: TextFormField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onChanged: onChanged,
        onFieldSubmitted: (_) => onSubmitted(),
        style: const TextStyle(
          color: AppColors.white,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        cursorColor: AppColors.electricBlueBright,
        decoration: onboardingInputDecoration(
          label: 'Full Name',
          hint: 'Enter your full name',
          prefixIcon: Icons.person_outline_rounded,
        ),
      ),
    );
  }
}

/// Step 2: Date of Birth picker.
class DateOfBirthStepView extends StatelessWidget {
  const DateOfBirthStepView({
    super.key,
    required this.selectedDate,
    required this.onDateSelected,
  });

  final DateTime? selectedDate;
  final ValueChanged<DateTime> onDateSelected;

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatDate(DateTime date) {
    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  int _calculateAge(DateTime birthDate) {
    final now = DateTime.now();
    var age = now.year - birthDate.year;
    if (now.month < birthDate.month ||
        (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final maxDate = DateTime(now.year - 8, now.month, now.day);
    final initialDate = selectedDate ?? DateTime(now.year - 20, 1, 1);
    final safeInitial = initialDate.isAfter(maxDate) ? maxDate : initialDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: DateTime(1940, 1, 1),
      lastDate: maxDate,
      helpText: 'SELECT YOUR BIRTH DATE',
      builder: (dialogContext, child) {
        return Theme(
          data: Theme.of(dialogContext).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.electricBlue,
              onPrimary: AppColors.white,
              surface: AppColors.cardNavy,
              onSurface: AppColors.white,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: AppColors.cardNavy,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null) {
      onDateSelected(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDate = selectedDate != null;

    return OnboardingQuestionCard(
      question: 'When were you born?',
      subtitle: 'This helps tailor age-appropriate performance insights.',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _pickDate(context),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              color: hasDate
                  ? AppColors.electricBlue.withValues(alpha: 0.14)
                  : AppColors.inputFill,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasDate ? AppColors.electricBlue : AppColors.inputBorder,
                width: hasDate ? 1.8 : 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: AppColors.electricBlueBright,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasDate
                            ? _formatDate(selectedDate!)
                            : 'Tap to choose your birth date',
                        style: TextStyle(
                          color: hasDate
                              ? AppColors.white
                              : AppColors.mutedWhite,
                          fontSize: 16.5,
                          fontWeight:
                              hasDate ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      if (hasDate) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${_calculateAge(selectedDate!)} years old',
                          style: const TextStyle(
                            color: AppColors.electricBlueBright,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.edit_calendar_rounded,
                  color: AppColors.mutedWhite,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Step 3: Gender single-choice cards.
class GenderStepView extends StatelessWidget {
  const GenderStepView({
    super.key,
    required this.selectedGender,
    required this.onSelected,
  });

  final String? selectedGender;
  final ValueChanged<String> onSelected;

  static const List<({String label, IconData icon})> _options = [
    (label: 'Male', icon: Icons.male_rounded),
    (label: 'Female', icon: Icons.female_rounded),
    (label: 'Other', icon: Icons.transgender_rounded),
    (label: 'Prefer not to say', icon: Icons.shield_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return OnboardingQuestionCard(
      question: "What's your gender?",
      subtitle: 'Choose one option below.',
      child: Column(
        children: [
          for (var i = 0; i < _options.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            SelectableOptionCard(
              title: _options[i].label,
              icon: _options[i].icon,
              isSelected: selectedGender == _options[i].label,
              onTap: () => onSelected(_options[i].label),
            ),
          ],
        ],
      ),
    );
  }
}

/// Step 4: Scrollable decimal weight picker in kilograms.
class WeightStepView extends StatefulWidget {
  const WeightStepView({
    super.key,
    required this.weightKg,
    required this.onChanged,
  });

  final double weightKg;
  final ValueChanged<double> onChanged;

  @override
  State<WeightStepView> createState() => _WeightStepViewState();
}

class _WeightStepViewState extends State<WeightStepView> {
  static const int _minWholeKg = 30;
  static const int _maxWholeKg = 180;

  late int _wholeKg;
  late int _tenthsKg;
  late FixedExtentScrollController _wholeController;
  late FixedExtentScrollController _tenthsController;

  @override
  void initState() {
    super.initState();
    final clamped = widget.weightKg.clamp(
      _minWholeKg.toDouble(),
      _maxWholeKg.toDouble() + 0.9,
    );
    _wholeKg = clamped.floor();
    _tenthsKg = ((clamped - _wholeKg) * 10).round().clamp(0, 9);
    _wholeController = FixedExtentScrollController(
      initialItem: _wholeKg - _minWholeKg,
    );
    _tenthsController = FixedExtentScrollController(
      initialItem: _tenthsKg,
    );
  }

  @override
  void dispose() {
    _wholeController.dispose();
    _tenthsController.dispose();
    super.dispose();
  }

  void _emitWeight() {
    final value = double.parse('$_wholeKg.$_tenthsKg');
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final formatted = '$_wholeKg.$_tenthsKg';

    return OnboardingQuestionCard(
      question: "What's your current weight?",
      subtitle: 'Scroll the wheels to set your weight in kilograms.',
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.electricBlue.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.electricBlue.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  formatted,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'kg',
                  style: TextStyle(
                    color: AppColors.electricBlueBright,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.electricBlue.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 92,
                      child: ListWheelScrollView.useDelegate(
                        controller: _wholeController,
                        physics: const FixedExtentScrollPhysics(),
                        itemExtent: 44,
                        diameterRatio: 1.4,
                        perspective: 0.004,
                        onSelectedItemChanged: (index) {
                          setState(() {
                            _wholeKg = _minWholeKg + index;
                          });
                          _emitWeight();
                        },
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: _maxWholeKg - _minWholeKg + 1,
                          builder: (context, index) {
                            final value = _minWholeKg + index;
                            final isSelected = value == _wholeKg;
                            return Center(
                              child: Text(
                                '$value',
                                style: TextStyle(
                                  color: isSelected
                                      ? AppColors.white
                                      : AppColors.hintWhite,
                                  fontSize: isSelected ? 22 : 17,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '.',
                        style: TextStyle(
                          color: AppColors.electricBlueBright,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: ListWheelScrollView.useDelegate(
                        controller: _tenthsController,
                        physics: const FixedExtentScrollPhysics(),
                        itemExtent: 44,
                        diameterRatio: 1.4,
                        perspective: 0.004,
                        onSelectedItemChanged: (index) {
                          setState(() {
                            _tenthsKg = index;
                          });
                          _emitWeight();
                        },
                        childDelegate: ListWheelChildBuilderDelegate(
                          childCount: 10,
                          builder: (context, index) {
                            final isSelected = index == _tenthsKg;
                            return Center(
                              child: Text(
                                '$index',
                                style: TextStyle(
                                  color: isSelected
                                      ? AppColors.white
                                      : AppColors.hintWhite,
                                  fontSize: isSelected ? 22 : 17,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Text(
                        'kg',
                        style: TextStyle(
                          color: AppColors.mutedWhite,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 5: Scrollable height picker in centimetres.
class HeightStepView extends StatefulWidget {
  const HeightStepView({
    super.key,
    required this.heightCm,
    required this.onChanged,
  });

  final int heightCm;
  final ValueChanged<int> onChanged;

  @override
  State<HeightStepView> createState() => _HeightStepViewState();
}

class _HeightStepViewState extends State<HeightStepView> {
  static const int _minHeightCm = 120;
  static const int _maxHeightCm = 230;

  late int _selectedHeight;
  late FixedExtentScrollController _controller;

  @override
  void initState() {
    super.initState();
    _selectedHeight = widget.heightCm.clamp(_minHeightCm, _maxHeightCm);
    _controller = FixedExtentScrollController(
      initialItem: _selectedHeight - _minHeightCm,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingQuestionCard(
      question: "What's your current height?",
      subtitle: 'Scroll to choose your height in centimetres.',
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.electricBlue.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.electricBlue.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$_selectedHeight',
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'cm',
                  style: TextStyle(
                    color: AppColors.electricBlueBright,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.electricBlue.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                ListWheelScrollView.useDelegate(
                  controller: _controller,
                  physics: const FixedExtentScrollPhysics(),
                  itemExtent: 46,
                  diameterRatio: 1.4,
                  perspective: 0.004,
                  onSelectedItemChanged: (index) {
                    final height = _minHeightCm + index;
                    setState(() {
                      _selectedHeight = height;
                    });
                    widget.onChanged(height);
                  },
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: _maxHeightCm - _minHeightCm + 1,
                    builder: (context, index) {
                      final value = _minHeightCm + index;
                      final isSelected = value == _selectedHeight;
                      return Center(
                        child: Text(
                          '$value cm',
                          style: TextStyle(
                            color: isSelected
                                ? AppColors.white
                                : AppColors.hintWhite,
                            fontSize: isSelected ? 22 : 17,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 6: Optional multi-select Athletic Goals + optional personal goal field.
class GoalsStepView extends StatelessWidget {
  const GoalsStepView({
    super.key,
    required this.selectedGoals,
    required this.mainGoalController,
    required this.onToggleGoal,
    required this.onMainGoalChanged,
  });

  final List<String> selectedGoals;
  final TextEditingController mainGoalController;
  final ValueChanged<String> onToggleGoal;
  final ValueChanged<String> onMainGoalChanged;

  static const List<String> goalOptions = [
    'Strength',
    'Power',
    'Balance',
    'Reaction Time',
    'Athletic Technique',
    'Overall Performance',
    'Competition Preparation',
  ];

  @override
  Widget build(BuildContext context) {
    return OnboardingQuestionCard(
      question: 'What would you like to improve?',
      subtitle: 'Optional — select any focus areas or tap NEXT to continue.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: goalOptions.map((goal) {
              final isSelected = selectedGoals.contains(goal);
              return FilterChip(
                label: Text(goal),
                selected: isSelected,
                onSelected: (_) => onToggleGoal(goal),
                showCheckmark: true,
                checkmarkColor: AppColors.white,
                labelStyle: TextStyle(
                  color: isSelected ? AppColors.white : AppColors.mutedWhite,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
                backgroundColor: AppColors.inputFill,
                selectedColor: AppColors.electricBlue,
                side: BorderSide(
                  color:
                      isSelected ? AppColors.electricBlue : AppColors.inputBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: mainGoalController,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            maxLines: 2,
            onChanged: onMainGoalChanged,
            style: const TextStyle(color: AppColors.white, fontSize: 15),
            cursorColor: AppColors.electricBlueBright,
            decoration: onboardingInputDecoration(
              label: 'Personal Goal (Optional)',
              hint: 'e.g., Improve my personal best this season',
              prefixIcon: Icons.flag_outlined,
            ),
          ),
        ],
      ),
    );
  }
}
