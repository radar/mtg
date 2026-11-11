# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Activate only if there are five colors among permanents you control.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Eye {3}\nArtifact\n{3}, {T}: Draw a card. Activate only if there are five colors among permanents you control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEye)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:eye) { ResolvePermanent("Parsed Eye", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reads the condition into requirements_met?" do
    rule = Magic::CardParser::Rules::ActivatedAbility.parse(text.lines[2].chomp)
    expect(rule.only_if).to eq("controller.colors_among_permanents >= 5")
  end

  it "can't be activated with fewer than five colors" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Serra Angel", owner: p1)
    ResolvePermanent("Waterspout Warden", owner: p1)

    expect(eye.activated_abilities.first.requirements_met?).to be(false)
  end

  it "can be activated with all five colors" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Serra Angel", owner: p1)
    ResolvePermanent("Waterspout Warden", owner: p1)
    ResolvePermanent("Shivan Dragon", owner: p1)
    ResolvePermanent("Vampire Nighthawk", owner: p1)

    expect(eye.activated_abilities.first.requirements_met?).to be(true)
  end
end
