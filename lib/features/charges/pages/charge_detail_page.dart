import 'package:flutter/material.dart';
import 'package:copro_mobile_app/core/constants/app_constants.dart';
import 'package:copro_mobile_app/shared/widgets/custom_app_bar.dart';

class ChargeDetailPage extends StatelessWidget {
  final String chargeId;

  const ChargeDetailPage({super.key, required this.chargeId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const CustomAppBar(
        title: 'Détail de la charge',
        centerTitle: true,
        automaticallyImplyLeading: true,
      ),
      body: const Center(
        child: Text('Page de détail - À implémenter'),
      ),
    );
  }
}
