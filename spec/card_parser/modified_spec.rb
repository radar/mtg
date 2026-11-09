# frozen_string_literal: true

require "spec_helper"

RSpec.describe "modified creatures" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Thing {2}\nCreature — Construct\n#{line}\n2/2\n"))
  end

  it "grants a keyword while ~ is modified" do
    source = source_for("~ has flying as long as it's modified.")
    expect(source).to include("source.modified?")
  end

  it "targets modified creatures" do
    source = source_for("Whenever ~ attacks, put a +1/+1 counter on target modified creature you control.")
    expect(source).to include("select(&:modified?)")
  end

  it "grants keywords to modified creatures you control" do
    source = source_for("Modified creatures you control have trample.")
    expect(source).to include("select(&:modified?)")
  end
end
