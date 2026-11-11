# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}, Tap ten untapped Elves you control: Each opponent loses 10 life and you gain 10 life.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Elf Blade {2}{B}{G}\nLegendary Creature — Elf Noble\nMenace\n{T}, Tap ten untapped Elves you control: Each opponent loses 10 life and you gain 10 life.\n2/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedElfBlade)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:blade) { ResolvePermanent("Parsed Elf Blade", owner: p1) }
  let(:ability) { blade.activated_abilities.first }

  def elves(count) = Array.new(count) { ResolvePermanent("Llanowar Elves", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "taps itself and ten other Elves, draining each opponent for 10" do
    tapped = elves(10)
    p1.activate_ability(ability:) { _1.pay_multi_tap(tapped) }
    game.stack.resolve!

    expect(p2.life).to eq(10)
    expect(p1.life).to eq(30)
    expect(blade).to be_tapped
    expect(tapped).to all(be_tapped)
  end

  it "can't count itself among the ten" do
    others = elves(9)
    expect(ability.costs.last.can_pay?).to eq(false)
    expect { p1.activate_ability(ability:) { _1.pay_multi_tap([blade, *others]) } }.to raise_error(/Tap exactly 10/)
    expect(p2.life).to eq(20)
  end

  it "won't tap a non-Elf" do
    tapped = elves(9) + [ResolvePermanent("Grizzly Bears", owner: p1)]
    expect { p1.activate_ability(ability:) { _1.pay_multi_tap(tapped) } }.to raise_error(/Tap exactly 10/)
  end
end
