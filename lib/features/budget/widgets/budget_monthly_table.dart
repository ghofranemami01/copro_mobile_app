import 'package:flutter/material.dart';
import 'package:copro_mobile_app/data/models/budget_model.dart';

class BudgetMonthlyTable extends StatelessWidget {
  final List<BudgetMensuel> data;

  const BudgetMonthlyTable({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 16,
        columns: const [
          DataColumn(label: Text('Mois')),
          DataColumn(label: Text('Budget prévu')),
          DataColumn(label: Text('Cotisations')),
          DataColumn(label: Text('Encaissé')),
          DataColumn(label: Text('Reste')),
          DataColumn(label: Text('Dépenses')),
          DataColumn(label: Text('Solde')),
        ],
        rows: data
            .map((m) => DataRow(cells: [
                  DataCell(Text(m.label)),
                  DataCell(Text('${m.montantPrevu.toStringAsFixed(0)} DT')),
                  DataCell(
                      Text('${m.cotisationsAttendues.toStringAsFixed(0)} DT')),
                  DataCell(Text('${m.encaisse.toStringAsFixed(0)} DT',
                      style: const TextStyle(color: Colors.green))),
                  DataCell(Text('${m.resteAEncaisser.toStringAsFixed(0)} DT',
                      style: const TextStyle(color: Colors.orange))),
                  DataCell(Text('${m.depenses.toStringAsFixed(0)} DT',
                      style: const TextStyle(color: Colors.red))),
                  DataCell(Text(
                      '${m.solde >= 0 ? '+' : ''}${m.solde.toStringAsFixed(0)} DT',
                      style: TextStyle(
                          color: m.solde >= 0 ? Colors.green : Colors.red))),
                ]))
            .toList(),
      ),
    );
  }
}
