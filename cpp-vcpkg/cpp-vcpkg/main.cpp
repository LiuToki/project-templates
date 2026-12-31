#include <iostream>
#include <string_view>

#include "version.h"

int main(int argc, char* argv[])
{
    if (argc == 2 && std::string_view{argv[1]} == "--version") {
        std::cout << "Product: " << version::product::name << ' ' << version::product::full << '\n'
                  << "Application: " << version::name << ' ' << version::full << '\n'
                  << "Compiler: " << version::compiler_id << ' ' << version::compiler_version << '\n';
        return 0;
    }

    std::cout << "Hi!" << std::endl;
    return 0;
}
