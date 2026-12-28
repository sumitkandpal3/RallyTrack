import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../widgets/common.dart';
import '../../widgets/submission_list.dart';

class MyVehiclesScreen extends StatefulWidget {
  const MyVehiclesScreen({super.key});

  @override
  State<MyVehiclesScreen> createState() => _MyVehiclesScreenState();
}

class _MyVehiclesScreenState extends State<MyVehiclesScreen> {
  SubmissionStatus? _status;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l.navMyVehicles)),
    body: Column(
      children: [
        StatusFilter(value: _status, onChanged: (s) => setState(() => _status = s)),
        Expanded(child: SubmissionList(status: _status, showCampaign: true)),
      ],
    ),
  );
}
