# User-defined functions, including recursion
def square(n):
    return n * n

def factorial(n):
    if n <= 1:
        return 1
    return n * factorial(n - 1)

square(6)
factorial(5)
