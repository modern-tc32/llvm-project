//===-- TC32IRFixupPass.cpp - Fix IR for TC32 target ----------------------===//
//
// Replaces ARM-specific inline assembly that TC32 doesn't support with
// compatible alternatives, and rejects unsupported atomic operations. This
// eliminates the need for the external fix_ir.py script.
//
// Transformations:
//   - atomic IR / llvm.arm.ldrex / llvm.arm.strex -> explicit error
//   - llvm.arm.hint  -> erased
//   - inline asm "sev" -> erased
//   - inline asm "cpsid i" -> volatile store 0 to reg_irq_en
//   - inline asm "cpsie i" -> volatile store 1 to reg_irq_en
//   - inline asm "mrs ..., PRIMASK" -> "tmrss ..."
//   - inline asm "msr PRIMASK, ..." -> "tmssr ..."
//   - other inline asm "mrs ..." -> zero value / erased
//   - other inline asm "msr ..." -> erased
//
// Only an asm string holding exactly one of these instructions is rewritten. If
// one of them is part of a longer string, that is an error: replacing the whole
// string would silently drop the other instructions.
//
//===----------------------------------------------------------------------===//

#include "ARM.h"
#include "llvm/IR/BasicBlock.h"
#include "llvm/IR/Constants.h"
#include "llvm/IR/Function.h"
#include "llvm/IR/IRBuilder.h"
#include "llvm/IR/InlineAsm.h"
#include "llvm/IR/Instructions.h"
#include "llvm/IR/IntrinsicInst.h"
#include "llvm/IR/Intrinsics.h"
#include "llvm/IR/IntrinsicsARM.h"
#include "llvm/IR/Module.h"
#include "llvm/Pass.h"

using namespace llvm;

#define DEBUG_TYPE "tc32-ir-fixup"

namespace {
class TC32IRFixup {
public:
  static constexpr uint32_t TC32RegIrqEnAddr = 0x800643;

  Function *getOrCreateCTTZHelper(Module &M) {
    if (Function *F = M.getFunction("__tc32_cttzsi2"))
      return F;

    LLVMContext &Ctx = M.getContext();
    Type *I32Ty = Type::getInt32Ty(Ctx);
    FunctionType *FTy = FunctionType::get(I32Ty, {I32Ty}, false);
    Function *F = Function::Create(FTy, GlobalValue::InternalLinkage,
                                   "__tc32_cttzsi2", M);
    F->setDoesNotThrow();
    F->setDoesNotAccessMemory();
    F->addFnAttr(Attribute::WillReturn);

    Argument *X = F->getArg(0);
    X->setName("x");

    BasicBlock *EntryBB = BasicBlock::Create(Ctx, "entry", F);
    BasicBlock *ZeroBB = BasicBlock::Create(Ctx, "zero", F);
    BasicBlock *LoopBB = BasicBlock::Create(Ctx, "loop", F);
    BasicBlock *ExitBB = BasicBlock::Create(Ctx, "exit", F);

    IRBuilder<> Builder(EntryBB);
    Value *IsZero = Builder.CreateICmpEQ(X, Builder.getInt32(0));
    Builder.CreateCondBr(IsZero, ZeroBB, LoopBB);

    Builder.SetInsertPoint(ZeroBB);
    Builder.CreateRet(Builder.getInt32(32));

    Builder.SetInsertPoint(LoopBB);
    PHINode *Count = Builder.CreatePHI(I32Ty, 2, "count");
    Count->addIncoming(Builder.getInt32(0), EntryBB);
    Value *Shifted = Builder.CreateLShr(X, Count, "shifted");
    Value *LSB = Builder.CreateAnd(Shifted, Builder.getInt32(1), "lsb");
    Value *Done = Builder.CreateICmpNE(LSB, Builder.getInt32(0));
    Value *Next = Builder.CreateAdd(Count, Builder.getInt32(1), "next");
    Builder.CreateCondBr(Done, ExitBB, LoopBB);
    Count->addIncoming(Next, LoopBB);

    Builder.SetInsertPoint(ExitBB);
    Builder.CreateRet(Count);

    return F;
  }

  // Splits an asm string into statements, without comments and blank ones.
  static void getAsmStatements(StringRef Asm,
                               SmallVectorImpl<StringRef> &Statements) {
    SmallVector<StringRef, 4> Lines;
    Asm.split(Lines, '\n', /*MaxSplit=*/-1, /*KeepEmpty=*/false);
    for (StringRef Line : Lines) {
      SmallVector<StringRef, 4> Parts;
      Line.split('@').first.split(Parts, ';', /*MaxSplit=*/-1,
                                  /*KeepEmpty=*/false);
      for (StringRef Part : Parts)
        if (!Part.trim().empty())
          Statements.push_back(Part.trim());
    }
  }

  static StringRef getMnemonic(StringRef Statement) {
    return Statement.take_until([](char C) { return isSpace(C); });
  }

  static bool isRewrittenMnemonic(StringRef Mnemonic) {
    return Mnemonic == "sev" || Mnemonic == "cpsid" || Mnemonic == "cpsie" ||
           Mnemonic == "mrs" || Mnemonic == "msr";
  }

  static StringRef getSystemRegisterName(StringRef LowerAsm, bool IsMRS) {
    StringRef Args = LowerAsm.drop_front(3).trim();
    size_t Comma = Args.find(',');
    if (Comma == StringRef::npos)
      return {};
    return (IsMRS ? Args.drop_front(Comma + 1) : Args.take_front(Comma)).trim();
  }

  bool rejectUnsupportedInstruction(Instruction &I,
                                    SmallVectorImpl<Instruction *> &ToErase,
                                    StringRef Msg) {
    I.getContext().emitError(&I, Msg);
    if (!I.getType()->isVoidTy())
      I.replaceAllUsesWith(PoisonValue::get(I.getType()));
    ToErase.push_back(&I);
    return true;
  }

  bool rejectAtomicIR(Instruction &I,
                      SmallVectorImpl<Instruction *> &ToErase) {
    if (auto *LI = dyn_cast<LoadInst>(&I)) {
      if (LI->isAtomic() && LI->getSyncScopeID() != SyncScope::SingleThread)
        return rejectUnsupportedInstruction(
            I, ToErase, "TC32 does not support atomic operations");
      return false;
    }

    if (auto *SI = dyn_cast<StoreInst>(&I)) {
      if (SI->isAtomic() && SI->getSyncScopeID() != SyncScope::SingleThread)
        return rejectUnsupportedInstruction(
            I, ToErase, "TC32 does not support atomic operations");
      return false;
    }

    if (isa<AtomicRMWInst>(I) || isa<AtomicCmpXchgInst>(I))
      return rejectUnsupportedInstruction(
          I, ToErase, "TC32 does not support atomic operations");

    if (auto *FI = dyn_cast<FenceInst>(&I)) {
      if (FI->getSyncScopeID() != SyncScope::SingleThread)
        return rejectUnsupportedInstruction(
            I, ToErase, "TC32 does not support atomic operations");
      return false;
    }

    return false;
  }

  bool handleIntrinsic(IntrinsicInst *II,
                       SmallVectorImpl<Instruction *> &ToErase) {
    switch (II->getIntrinsicID()) {
    case Intrinsic::cttz:
      if (II->getType()->isIntegerTy(32)) {
        IRBuilder<> Builder(II);
        CallInst *Call = Builder.CreateCall(getOrCreateCTTZHelper(*II->getModule()),
                                            {II->getArgOperand(0)});
        Call->setTailCallKind(CallInst::TCK_Tail);
        II->replaceAllUsesWith(Call);
        ToErase.push_back(II);
        return true;
      }
      return false;
    case Intrinsic::arm_ldrex:
    case Intrinsic::arm_strex:
      return rejectUnsupportedInstruction(
          *II, ToErase, "TC32 does not support atomic operations");
    case Intrinsic::arm_hint: {
      // hint (sev, wfe, etc.) -> erase
      ToErase.push_back(II);
      return true;
    }
    default:
      return false;
    }
  }

  bool handleInlineAsm(CallInst *CI,
                       SmallVectorImpl<Instruction *> &ToErase) {
    auto *IA = cast<InlineAsm>(CI->getCalledOperand());
    std::string LowerAsm = IA->getAsmString().lower();

    SmallVector<StringRef, 4> Statements;
    getAsmStatements(LowerAsm, Statements);
    if (none_of(Statements, [](StringRef Statement) {
          return isRewrittenMnemonic(getMnemonic(Statement));
        }))
      return false;

    if (Statements.size() != 1)
      return rejectUnsupportedInstruction(
          *CI, ToErase,
          "TC32 supports sev, cpsid, cpsie, mrs and msr only as the single "
          "instruction of an inline asm statement");

    StringRef Statement = Statements.front();
    StringRef Mnemonic = getMnemonic(Statement);

    if (Mnemonic == "sev") {
      // sev -> erase
      if (!CI->getType()->isVoidTy())
        CI->replaceAllUsesWith(UndefValue::get(CI->getType()));
      ToErase.push_back(CI);
      return true;
    }

    if (Mnemonic == "cpsid" || Mnemonic == "cpsie") {
      if (Statement.drop_front(Mnemonic.size()).trim() != "i")
        return rejectUnsupportedInstruction(
            *CI, ToErase, "TC32 supports only the i flag of cpsid and cpsie");

      IRBuilder<> Builder(CI);
      Value *RegIrqEn = Builder.CreateIntToPtr(
          Builder.getInt32(TC32RegIrqEnAddr), PointerType::getUnqual(CI->getContext()));
      Value *Enabled = Builder.getInt8(Mnemonic == "cpsie" ? 1 : 0);
      Builder.CreateAlignedStore(Enabled, RegIrqEn, Align(1))->setVolatile(true);
      if (!CI->getType()->isVoidTy())
        CI->replaceAllUsesWith(UndefValue::get(CI->getType()));
      ToErase.push_back(CI);
      return true;
    }

    if (Mnemonic == "mrs") {
      if (getSystemRegisterName(Statement, /*IsMRS=*/true) == "primask") {
        InlineAsm *NewIA = InlineAsm::get(
            IA->getFunctionType(), "tmrss ${0}", IA->getConstraintString(),
            IA->hasSideEffects(), IA->isAlignStack(), IA->getDialect());
        CI->setCalledOperand(NewIA);
        return true;
      }

      // TC32 has no ARM system registers beyond the IRQ state register handled
      // above; model other reads as zero.
      if (!CI->getType()->isVoidTy())
        CI->replaceAllUsesWith(Constant::getNullValue(CI->getType()));
      ToErase.push_back(CI);
      return true;
    }

    if (Mnemonic == "msr") {
      if (getSystemRegisterName(Statement, /*IsMRS=*/false) == "primask") {
        InlineAsm *NewIA = InlineAsm::get(
            IA->getFunctionType(), "tmssr ${0}", IA->getConstraintString(),
            IA->hasSideEffects(), IA->isAlignStack(), IA->getDialect());
        CI->setCalledOperand(NewIA);
        return true;
      }

      // TC32 has no ARM system registers beyond the IRQ state register handled
      // above.
      if (!CI->getType()->isVoidTy())
        CI->replaceAllUsesWith(UndefValue::get(CI->getType()));
      ToErase.push_back(CI);
      return true;
    }

    return false;
  }
};

class TC32IRFixupPass : public FunctionPass {
public:
  static char ID;
  TC32IRFixupPass() : FunctionPass(ID) {}

  bool runOnFunction(Function &F) override { return runTC32IRFixup(F); }
};

} // end anonymous namespace

bool llvm::runTC32IRFixup(Function &F) {
  if (!F.getParent()->getTargetTriple().isTC32())
    return false;

  TC32IRFixup Fixup;
  bool Changed = false;
  SmallVector<Instruction *, 16> ToErase;

  for (auto &BB : F) {
    for (auto &I : BB) {
      Changed |= Fixup.rejectAtomicIR(I, ToErase);

      auto *CI = dyn_cast<CallInst>(&I);
      if (!CI)
        continue;

      if (Function *Callee = CI->getCalledFunction()) {
        StringRef Name = Callee->getName();
        if (Name.starts_with("__atomic_") || Name.starts_with("__sync_")) {
          Changed |= Fixup.rejectUnsupportedInstruction(
              *CI, ToErase, "TC32 does not support atomic operations");
          continue;
        }
      }

      if (auto *II = dyn_cast<IntrinsicInst>(CI)) {
        Changed |= Fixup.handleIntrinsic(II, ToErase);
      } else if (CI->isInlineAsm()) {
        Changed |= Fixup.handleInlineAsm(CI, ToErase);
      }
    }
  }

  for (auto *I : ToErase)
    I->eraseFromParent();

  return Changed;
}

char TC32IRFixupPass::ID = 0;

INITIALIZE_PASS(TC32IRFixupPass, DEBUG_TYPE,
                "TC32 IR fixup pass", false, false)

FunctionPass *llvm::createTC32IRFixupPass() {
  return new TC32IRFixupPass();
}
