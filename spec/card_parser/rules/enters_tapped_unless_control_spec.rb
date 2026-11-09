# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::EntersTappedUnlessControl do
  it "writes enters_tapped? checking for the basic land type" do
    text = "Test Arena\nLand\n~ enters tapped unless you control a Mountain.\n{T}: Add {R}.\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include('def enters_tapped? = controller.permanents.by_any_type("Mountain").none?')
  end
end
