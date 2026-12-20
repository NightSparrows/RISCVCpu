int main(void) {
  volatile unsigned int a[17];

  a[0] = 11;
  a[8] = 22;
  a[16] = 33;

  return a[0];
}