#include "gcrt/render_profile.hpp"
#include <cassert>
#include <iostream>
using gcrt::render_profile_divisor;
static_assert(render_profile_divisor(nullptr,false)==1);
static_assert(render_profile_divisor(nullptr,true)==1);
static_assert(render_profile_divisor("1",true)==1);
static_assert(render_profile_divisor("2",false)==2);
static_assert(render_profile_divisor("2",true)==0);
static_assert(render_profile_divisor("",false)==0);
static_assert(render_profile_divisor("20",false)==0);
static_assert(render_profile_divisor("0",false)==0);
int main(){std::cout << "Native and low-power render profile validation: PASS\n";}
