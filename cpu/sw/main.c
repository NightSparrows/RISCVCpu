int main(void) {
  volatile unsigned int a[17];

  a[0] = 1;
  a[16] = 2;

  unsigned int sum = 0;

  for (unsigned int i = 0; i < 16; ++i) {
    sum += a[0];
    sum += a[16];
  }

  return sum;
}