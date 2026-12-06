import '../datasources/employee_salary_datasource.dart';
import '../models/employee_salary_model.dart';
import '../models/employee_salary_history_model.dart';

class EmployeeSalaryRepository {
  final EmployeeSalaryDatasource _datasource;
  EmployeeSalaryRepository(this._datasource);

  Future<List<EmployeeSalaryModel>> getEmployeeSalaries() =>
      _datasource.fetchEmployeeSalaries();

  Future<List<EmployeeSalaryModel>> getByBranch(String branchId) =>
      _datasource.fetchByBranch(branchId);

  Future<EmployeeSalaryModel?> getByUser(String userId) =>
      _datasource.fetchByUser(userId);

  Future<void> addEmployeeSalary({
    required String userId,
    required String branchId,
    required double salary,
    required double commissionPercent,
    required double totalSales,
    required double totalSalesReturn,
  }) =>
      _datasource.insertEmployeeSalary(
        userId:            userId,
        branchId:          branchId,
        salary:            salary,
        commissionPercent: commissionPercent,
        totalSales:        totalSales,
        totalSalesReturn:  totalSalesReturn,
      );

  Future<void> updateEmployeeSalary({
    required String id,
    required double salary,
    required double commissionPercent,
  }) =>
      _datasource.updateEmployeeSalary(
        id: id,
        salary: salary,
        commissionPercent: commissionPercent,
      );

  Future<void> removeEmployeeSalary(String id) =>
      _datasource.deleteEmployeeSalary(id);

  Future<List<EmployeeSalaryHistoryModel>> getHistory(String employeeSalaryId) =>
      _datasource.fetchHistory(employeeSalaryId);
}
