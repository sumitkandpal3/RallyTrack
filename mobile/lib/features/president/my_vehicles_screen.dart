import 'package:flutter/material.dart';

import '../../widgets/common.dart';
import '../../widgets/submission_list.dart';

class MyVehiclesScreen extends StatelessWidget {
  const MyVehiclesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l.navMyVehicles)),
    body: const SubmissionList(showCampaign: true),
  );
}
