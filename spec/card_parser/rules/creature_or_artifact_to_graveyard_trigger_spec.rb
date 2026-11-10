# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever another creature or artifact you control is put into a graveyard from the battlefield" do
  include_context "two player game"

  let(:text) do
    "Parsed Puppeteer {1}{B}\nCreature — Human\nWhenever another creature or artifact you control is put into a " \
      "graveyard from the battlefield, each opponent loses 1 life.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPuppeteer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Puppeteer", owner: p1)
    go_to_main_phase!
  end

  def settle_stack
    game.settle!
    game.stack.resolve! until game.stack.empty?
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "drains when another creature of yours dies" do
    ResolvePermanent("Grizzly Bears", owner: p1).destroy!
    settle_stack

    expect(p2.life).to eq(19)
  end

  it "ignores an opponent's creature" do
    ResolvePermanent("Grizzly Bears", owner: p2).destroy!
    settle_stack

    expect(p2.life).to eq(20)
  end
end
