enum MealSlot {
  breakfast('早餐', 'breakfast'),
  lunch('午餐', 'lunch'),
  dinner('晚餐', 'dinner'),
  snack('加餐', 'snack');

  const MealSlot(this.label, this.apiValue);

  final String label;
  final String apiValue;
}
