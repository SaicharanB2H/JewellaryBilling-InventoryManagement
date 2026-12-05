import 'package:flutter_test/flutter_test.dart';
import 'package:price_calculator/database/database_helper.dart';
import 'package:price_calculator/models/customer.dart';
import 'package:price_calculator/models/invoice.dart';
import 'package:price_calculator/models/product.dart';
import 'package:price_calculator/providers/customer_provider.dart';
import 'package:price_calculator/services/customer_service.dart';
import 'package:price_calculator/services/invoice_service.dart';

class MemoryCustomerDatabase implements DatabaseHelper {
  final List<Customer> customers = [];

  @override
  Future<Customer?> getCustomerByPhone(String phone) async {
    for (final customer in customers) {
      if (customer.phone.trim() == phone.trim()) return customer;
    }
    return null;
  }

  @override
  Future<int> insertCustomer(Customer customer) async {
    final id = customers.length + 1;
    // Exercise the same model serialization used for persistent records.
    customers.add(Customer.fromMap(customer.copyWith(id: id).toMap()));
    return id;
  }

  @override
  Future<String> generateInvoiceNumber() async => 'INV-001';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class StoredCustomerService extends CustomerService {
  StoredCustomerService(this.database);
  final MemoryCustomerDatabase database;

  @override
  Future<List<Customer>> getAllCustomers() async => List.of(database.customers);
}

Future<Invoice> createBill(InvoiceService service, String name, String phone) =>
    service.createInvoiceFromBillItems(
      customerName: name,
      customerPhone: phone,
      billItems: [],
      goldRate: 0,
      silverRate: 185,
      userId: 1,
    );

void main() {
  test(
    'billing saves name and mobile and refresh exposes new customers',
    () async {
      final database = MemoryCustomerDatabase();
      final service = InvoiceService(databaseHelper: database);
      final provider = CustomerProvider(
        customerService: StoredCustomerService(database),
      );
      addTearDown(provider.dispose);
      await provider.loadCustomers();
      expect(provider.customers, isEmpty);

      final invoice = await createBill(service, '  Anjali  ', '  9876543210  ');
      await provider.refresh();

      expect(provider.customers.single.name, 'Anjali');
      expect(provider.customers.single.phone, '9876543210');
      expect(invoice.customerId, provider.customers.single.id);

      // A fresh provider reads the saved record rather than a previous UI cache.
      final reopened = CustomerProvider(
        customerService: StoredCustomerService(database),
      );
      addTearDown(reopened.dispose);
      await reopened.loadCustomers();
      expect(reopened.customers.single.phone, '9876543210');
    },
  );

  test(
    'repeat bills reuse exact mobile matches without duplicating customers',
    () async {
      final database = MemoryCustomerDatabase();
      final service = InvoiceService(databaseHelper: database);
      final first = await createBill(service, 'Anjali', '9876543210');
      final second = await createBill(service, 'Anjali', ' 9876543210 ');
      expect(second.customerId, first.customerId);
      expect(database.customers, hasLength(1));

      // This number is a substring of the first customer's number.
      final other = await createBill(service, 'Ravi', '987654321');
      expect(other.customerId, isNot(first.customerId));
      expect(database.customers, hasLength(2));
      expect(database.customers.last.name, 'Ravi');
    },
  );

  test('refresh preserves active name or mobile searches', () async {
    final database = MemoryCustomerDatabase();
    final service = InvoiceService(databaseHelper: database);
    await createBill(service, 'Anjali', '9876543210');
    final provider = CustomerProvider(
      customerService: StoredCustomerService(database),
    );
    addTearDown(provider.dispose);
    await provider.loadCustomers();
    await provider.searchCustomers('987');
    await createBill(service, 'Ravi', '9123456780');
    await provider.refresh();
    expect(provider.customers.single.name, 'Anjali');
    provider.clearSearch();
    expect(provider.customers, hasLength(2));
    await provider.searchCustomers('ravi');
    expect(provider.customers.single.phone, '9123456780');
  });

  test('blank names are rejected without creating a customer', () async {
    final database = MemoryCustomerDatabase();
    final service = InvoiceService(databaseHelper: database);
    await expectLater(createBill(service, '  ', '9876543210'), throwsException);
    expect(database.customers, isEmpty);
  });

  test('final price discount is retained in invoice data and total', () async {
    final service = InvoiceService(databaseHelper: MemoryCustomerDatabase());
    Future<Invoice> discountedBill(double discount) =>
        service.createInvoiceFromBillItems(
          customerName: 'Anjali',
          customerPhone: '9876543210',
          billItems: [
            BillItemData(
              productName: 'Silver Anklet',
              productType: ProductType.silver,
              weight: 10,
              purity: 100,
              makingCharges: 0,
              wastagePercent: 0,
            ),
          ],
          goldRate: 0,
          silverRate: 100,
          userId: 1,
          discountAmount: discount,
        );

    final invoice = await discountedBill(100);
    expect(invoice.subtotal, 1000);
    expect(invoice.taxAmount, 30);
    expect(invoice.discountAmount, 100);
    expect(invoice.totalAmount, 930);
    final restored = Invoice.fromMap(invoice.toMap(), invoice.items);
    expect(restored.discountAmount, 100);
    expect(restored.totalAmount, 930);
    expect((await discountedBill(0)).totalAmount, 1030);
    expect((await discountedBill(1030)).totalAmount, 0);
    for (final invalid in [-1.0, 1031.0, double.nan, double.infinity]) {
      await expectLater(discountedBill(invalid), throwsException);
    }
  });

}
