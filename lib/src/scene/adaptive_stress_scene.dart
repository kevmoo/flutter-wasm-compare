import 'package:material_ui/material_ui.dart';

import 'stress_workload.dart';

class const AdaptiveStressScene({
  super.key,
  required final StressWorkload workload,
  required final int nodeCount,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final excludeSyntheticWorkload = nodeCount > 0;
    return Container(
      color: const Color(0xFF0D1117),
      child: ExcludeFocus(
        excluding: excludeSyntheticWorkload,
        child: ExcludeSemantics(
          excluding: excludeSyntheticWorkload,
          child: workload.build(context, nodeCount),
        ),
      ),
    );
  }
}
