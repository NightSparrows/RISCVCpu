int main(void) {
  volatile unsigned int n = 10;
  unsigned int sum = 0;

  for (unsigned int i = 1; i <= n; ++i)
    sum += i;

  return sum;
}