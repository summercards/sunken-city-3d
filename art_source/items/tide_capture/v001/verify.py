import sys
sys.path.insert(0,"scripts")
import run_verification as verify
verify.TESTS['visual-capture-outfit']=('tests/test_capture_outfit.gd',r'\[capture-outfit\] \d+ checks, 0 failures')
sys.exit(verify.main())
