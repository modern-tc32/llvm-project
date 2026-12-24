@ RUN: not llvm-mc -triple=thumbv7m-none-eabi %s 2>&1 | FileCheck %s

@ The vendor spellings are only for TC32.

@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tj label
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tmov r0, #1
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tloadr r0, [r1]
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tmrss r0
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tmssr r0
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  treti
@ CHECK-DAG: :[[@LINE+1]]:{{[0-9]+}}: error:
  tnand r0, r1
