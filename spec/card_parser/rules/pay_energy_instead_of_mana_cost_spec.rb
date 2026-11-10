# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::PayEnergyInsteadOfManaCost do
  include_context "two player game"

  let(:text) do
    "Parsed Energy Prayers {2}{G}\nEnchantment\n" \
      "You may cast creature spells with mana value 3 or less by paying {E} rather than paying their mana costs. " \
      "If you cast a spell this way, you may cast it as though it had flash.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEnergyPrayers)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Energy Prayers", owner: p1)
    p1.add_counter("energy", amount: 2)
  end

  def in_hand(name) = Card(name).tap { p1.hand.add(_1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "casts a creature with mana value 3 or less for {E}" do
    p1.cast(card: in_hand("Grizzly Bears"), pay_static_alternative: true)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
    expect(p1.energy).to eq(1)
  end

  it "does not apply to a creature with mana value 4 or more" do
    expect { p1.cast(card: in_hand("Baneslayer Angel"), pay_static_alternative: true) }.to raise_error(StandardError)
    expect(p1.energy).to eq(2)
  end
end
